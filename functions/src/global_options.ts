import {setGlobalOptions} from 'firebase-functions/v2';

// Must be imported first in index.ts, before any function is defined.
//
// The project has many functions. With a full CPU each, their running
// instances went over the region's Cloud Run CPU quota, so calls (e.g. the
// admin panel's "Unfinished accounts") and deploys were refused. A gen-1
// sized CPU share (about 1/6 CPU at 256 MiB, one request per instance) is
// plenty for this app and keeps well under the quota.
setGlobalOptions({
  cpu: 'gcf_gen1',
  maxInstances: 20,
});
