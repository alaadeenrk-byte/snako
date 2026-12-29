# Temporary App Store signing for CI, through the App Store Connect API.
#
#   ruby asc_signing.rb setup <bundle id>   creates an Apple Distribution
#       certificate (key made here, never leaves the runner) and an App Store
#       provisioning profile, installs both, and writes PROFILE_NAME,
#       CERT_ID and PROFILE_ID to $GITHUB_ENV.
#   ruby asc_signing.rb cleanup             deletes that profile and revokes
#       that certificate. Builds already uploaded keep working.
#
# Reads ASC_KEY_ID, ASC_ISSUER_ID and the key file
# $RUNNER_TEMP/asc/AuthKey_$ASC_KEY_ID.p8 (written by the workflow).
require "openssl"
require "net/http"
require "json"
require "base64"
require "fileutils"

KEY_ID = ENV.fetch("ASC_KEY_ID")
ISSUER = ENV.fetch("ASC_ISSUER_ID")
TMP = ENV.fetch("RUNNER_TEMP")
KEY_PATH = File.join(TMP, "asc", "AuthKey_#{KEY_ID}.p8")
API = "https://api.appstoreconnect.apple.com"

def b64url(data)
  Base64.urlsafe_encode64(data).delete("=")
end

def token
  key = OpenSSL::PKey::EC.new(File.read(KEY_PATH))
  header = b64url({ alg: "ES256", kid: KEY_ID, typ: "JWT" }.to_json)
  now = Time.now.to_i
  payload = b64url({ iss: ISSUER, iat: now, exp: now + 900, aud: "appstoreconnect-v1" }.to_json)
  input = "#{header}.#{payload}"
  der = key.dsa_sign_asn1(OpenSSL::Digest::SHA256.digest(input))
  seq = OpenSSL::ASN1.decode(der)
  raw = seq.value.map { |i| i.value.to_s(2).rjust(32, "\x00".b)[-32..] }.join
  "#{input}.#{b64url(raw)}"
end

def api(method, path, body = nil)
  uri = URI(API + path)
  req = { get: Net::HTTP::Get, post: Net::HTTP::Post, delete: Net::HTTP::Delete }[method].new(uri)
  req["Authorization"] = "Bearer #{token}"
  req["Content-Type"] = "application/json"
  req.body = body.to_json if body
  # The build machine's network can blip (a failed DNS lookup): retry only
  # when the connection could not be opened, so nothing is sent twice.
  attempts = 0
  begin
    attempts += 1
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.start
  rescue SocketError, Net::OpenTimeout, Errno::ECONNREFUSED, Errno::ECONNRESET,
         Errno::EHOSTUNREACH, Errno::ENETUNREACH => e
    raise if attempts >= 6
    warn "App Store Connect not reachable (#{e.class}); retrying in #{attempts * 10} s"
    sleep attempts * 10
    retry
  end
  res = begin
    http.request(req)
  ensure
    http.finish if http.started?
  end
  unless res.code.to_i.between?(200, 299)
    abort "App Store Connect API #{method.upcase} #{path} failed: #{res.code} #{res.body}"
  end
  res.body.to_s.empty? ? {} : JSON.parse(res.body)
end

def env_out(name, value)
  File.open(ENV.fetch("GITHUB_ENV"), "a") { |f| f.puts "#{name}=#{value}" }
end

def setup(bundle)
  stamp = Time.now.utc.strftime("%Y%m%d%H%M%S")

  # 1. Certificate: private key and CSR made here.
  rsa = OpenSSL::PKey::RSA.new(2048)
  csr = OpenSSL::X509::Request.new
  csr.version = 0
  csr.subject = OpenSSL::X509::Name.parse("/CN=Snako CI #{stamp}/O=Snako")
  csr.public_key = rsa.public_key
  csr.sign(rsa, OpenSSL::Digest::SHA256.new)
  cert = api(:post, "/v1/certificates", {
    data: { type: "certificates", attributes: { certificateType: "DISTRIBUTION", csrContent: csr.to_pem } }
  })["data"]
  cert_id = cert["id"]
  env_out("CERT_ID", cert_id)
  x509 = OpenSSL::X509::Certificate.new(Base64.decode64(cert["attributes"]["certificateContent"]))

  # 2. Import into a temporary keychain that codesign will search.
  pass = OpenSSL::Random.random_bytes(12).unpack1("H*")
  # Key and certificate go in as separate files: macOS "security" cannot read
  # PKCS#12 files written by OpenSSL 3.
  key_path = File.join(TMP, "dist-key.pem")
  cert_path = File.join(TMP, "dist-cert.cer")
  File.write(key_path, rsa.to_pem)
  File.binwrite(cert_path, x509.to_der)
  kc = File.join(TMP, "signing.keychain-db")
  sh = lambda { |*cmd| system(*cmd) or abort("command failed: #{cmd.first} #{cmd[1]}") }
  sh.call("security", "create-keychain", "-p", pass, kc)
  sh.call("security", "set-keychain-settings", "-lut", "21600", kc)
  sh.call("security", "unlock-keychain", "-p", pass, kc)
  sh.call("security", "import", key_path, "-k", kc, "-t", "priv", "-f", "openssl", "-T", "/usr/bin/codesign", "-T", "/usr/bin/security")
  sh.call("security", "import", cert_path, "-k", kc, "-t", "cert", "-f", "x509")
  wwdr = File.join(TMP, "AppleWWDRCAG3.cer")
  if system("curl", "-fsSL", "-o", wwdr, "https://www.apple.com/certificateauthority/AppleWWDRCAG3.cer")
    system("security", "import", wwdr, "-k", kc, "-t", "cert", "-f", "x509")
  end
  sh.call("security", "set-key-partition-list", "-S", "apple-tool:,apple:,codesign:", "-s", "-k", pass, kc, out: File::NULL)
  existing = `security list-keychains -d user`.split.map { |k| k.delete('"') }
  sh.call("security", "list-keychains", "-d", "user", "-s", kc, *existing)
  File.delete(key_path, cert_path)
  system("security", "find-identity", "-v", "-p", "codesigning", kc)

  # 3. App Store profile for the bundle ID with that certificate.
  ids = api(:get, "/v1/bundleIds?filter[identifier]=#{bundle}&limit=200")["data"]
  bid = ids.find { |b| b["attributes"]["identifier"] == bundle } or abort "Bundle ID #{bundle} not found"
  name = "Snako CI #{bundle} #{stamp}"
  prof = api(:post, "/v1/profiles", {
    data: {
      type: "profiles",
      attributes: { name: name, profileType: "IOS_APP_STORE" },
      relationships: {
        bundleId: { data: { type: "bundleIds", id: bid["id"] } },
        certificates: { data: [{ type: "certificates", id: cert_id }] }
      }
    }
  })["data"]
  env_out("PROFILE_ID", prof["id"])
  content = Base64.decode64(prof["attributes"]["profileContent"])
  uuid = prof["attributes"]["uuid"]
  [File.expand_path("~/Library/MobileDevice/Provisioning Profiles"),
   File.expand_path("~/Library/Developer/Xcode/UserData/Provisioning Profiles")].each do |dir|
    FileUtils.mkdir_p(dir)
    File.binwrite(File.join(dir, "#{uuid}.mobileprovision"), content)
  end
  env_out("PROFILE_NAME", name)
  puts "Signing ready: certificate #{cert_id}, profile \"#{name}\" (#{uuid})"
end

def try_delete(path)
  api(:delete, path)
rescue SystemExit, StandardError => e
  warn "could not delete #{path}: #{e.message}"
end

def cleanup
  if (p = ENV["PROFILE_ID"]) && !p.empty?
    try_delete("/v1/profiles/#{p}")
  end
  if (c = ENV["CERT_ID"]) && !c.empty?
    try_delete("/v1/certificates/#{c}")
  end
  kc = File.join(TMP, "signing.keychain-db")
  system("security", "delete-keychain", kc) if File.exist?(kc)
  puts "Temporary signing removed."
end

case ARGV[0]
when "setup" then setup(ARGV.fetch(1))
when "cleanup" then cleanup
else abort "usage: asc_signing.rb setup <bundle id> | cleanup"
end
