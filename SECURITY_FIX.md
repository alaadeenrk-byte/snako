# Security Fix: Removing Stripe API Keys from Git History

## ⚠️ CRITICAL: Your Stripe API Keys Were Exposed

**IMMEDIATE ACTION REQUIRED:**

1. **Revoke the exposed keys in Stripe Dashboard** (MOST IMPORTANT!)
   - Go to: https://dashboard.stripe.com/apikeys
   - Find and revoke these keys:
     - `sk_live_YOUR_STRIPE_LIVE_SECRET_KEY_HERE`
     - `pk_live_YOUR_STRIPE_LIVE_PUBLISHABLE_KEY_HERE`
   - Create new keys if needed

2. **Remove keys from git history** (see instructions below)

3. **Set up secure key management** (see instructions below)

## Good News: Push Was Blocked!

GitHub's push protection **prevented** the keys from being pushed to the remote repository. However, they are still in your **local git history** and need to be removed.

## Step 1: Remove Secrets from Git History

### Option A: Using git filter-branch (Recommended for this case)

```bash
# Navigate to project root
cd /home/aminu-iliyasu/Desktop/Thesis_project_2026

# Remove the file from all commits
git filter-branch --force --index-filter \
  "git rm --cached --ignore-unmatch packages/shared_services/lib/services/stripe_payment_service.dart" \
  --prune-empty --tag-name-filter cat -- --all

# Force push (WARNING: This rewrites history - only do this if you're the only one working on this repo)
# If others are using this repo, coordinate with them first!
git push origin --force --all
```

### Option B: Using BFG Repo-Cleaner (Faster, but requires Java)

```bash
# Install BFG (if not installed)
# Download from: https://rtyley.github.io/bfg-repo-cleaner/

# Remove the secrets
java -jar bfg.jar --replace-text passwords.txt

# Clean up
git reflog expire --expire=now --all
git gc --prune=now --aggressive
```

### Option C: Create a new commit (Simplest, but keys remain in history)

If you're okay with the keys staying in old commits (not recommended for production), you can just commit the fix:

```bash
git add packages/shared_services/lib/services/stripe_payment_service.dart
git commit -m "Security: Remove hardcoded Stripe API keys"
git push
```

**Note:** Option C is NOT recommended if this is a production repository. Use Option A or B to completely remove the keys from history.

## Step 2: Set Up Secure Key Management

### For Local Development:

1. **Create a local config file** (already gitignored):
   ```bash
   cd packages/shared_services/lib/services
   cp stripe_config_local.dart.example stripe_config_local.dart
   ```

2. **Edit `stripe_config_local.dart`** and add your real keys:
   ```dart
   class StripeConfigLocal {
     static const String testSecretKey = 'sk_test_YOUR_ACTUAL_KEY';
     static const String testPublishableKey = 'pk_test_YOUR_ACTUAL_KEY';
     static const String liveSecretKey = 'sk_live_YOUR_ACTUAL_KEY';
     static const String livePublishableKey = 'pk_live_YOUR_ACTUAL_KEY';
   }
   ```

3. **Update `stripe_payment_service.dart`** to use the local config:
   ```dart
   // At the top of the file, add:
   import 'stripe_config_local.dart' if (dart.library.io) 'stripe_config_local.dart';
   
   // Then update the keys:
   static const String _testSecretKey = StripeConfigLocal.testSecretKey;
   static const String _testPublishableKey = StripeConfigLocal.testPublishableKey;
   static const String _liveSecretKey = StripeConfigLocal.liveSecretKey;
   static const String _livePublishableKey = StripeConfigLocal.livePublishableKey;
   ```

### For Production/CI/CD:

Use environment variables or a secure secrets management service:
- GitHub Secrets (for GitHub Actions)
- AWS Secrets Manager
- Google Cloud Secret Manager
- Environment variables in your CI/CD pipeline

## Step 3: Verify the Fix

1. **Check that keys are removed:**
   ```bash
   git log --all --full-history -- packages/shared_services/lib/services/stripe_payment_service.dart
   ```

2. **Try pushing again:**
   ```bash
   git push
   ```

3. **Verify .gitignore is working:**
   ```bash
   git status
   # stripe_config_local.dart should NOT appear in the list
   ```

## Best Practices Going Forward

1. **Never commit secrets** - Always use environment variables or gitignored config files
2. **Use test keys for development** - Never use live keys in development
3. **Rotate keys regularly** - Especially if they might have been exposed
4. **Use secret scanning** - GitHub automatically scans for secrets (which is why your push was blocked!)
5. **Review commits before pushing** - Use `git log -p` to review changes

## Additional Resources

- [GitHub Secret Scanning](https://docs.github.com/en/code-security/secret-scanning)
- [Stripe Security Best Practices](https://stripe.com/docs/security/guide)
- [OWASP Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html)

