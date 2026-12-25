// Separate codebase on purpose: it needs the App Store Connect secrets, and a
// function that declares secrets cannot be deployed until they exist. Keeping
// it here means deploying the main `functions` codebase never depends on
// them. See tester_program.ts for the flow.

import {setGlobalOptions} from 'firebase-functions/v2';
import {defineSecret} from 'firebase-functions/params';
import {onRequest} from 'firebase-functions/v2/https';
import {logger} from 'firebase-functions';
import {initializeApp} from 'firebase-admin/app';
import {FieldValue, getFirestore} from 'firebase-admin/firestore';
import {
  addTestFlightTester,
  ascToken,
  overLimit,
  parseSignup,
  planFor,
  mergeProgram,
  DEFAULT_PROGRAM,
  signupId,
  type Fetch,
  type ProgramConfig,
} from './tester_program';

setGlobalOptions({cpu: 'gcf_gen1', maxInstances: 5});
initializeApp();

const ASC_KEY_ID = defineSecret('ASC_KEY_ID');
const ASC_ISSUER_ID = defineSecret('ASC_ISSUER_ID');
const ASC_KEY_P8 = defineSecret('ASC_KEY_P8');

const ALLOWED_ORIGINS = new Set([
  'https://food-delivery-mvp-2026-customer.web.app',
  'https://food-delivery-mvp-2026-customer.firebaseapp.com',
]);
const DAY = 24 * 3600 * 1000;

export const testerSignup = onRequest(
  {region: 'europe-west1', secrets: [ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8], timeoutSeconds: 30},
  async (request, response) => {
    const origin = request.get('origin') || '';
    if (ALLOWED_ORIGINS.has(origin)) {
      response.set('Access-Control-Allow-Origin', origin);
      response.set('Vary', 'Origin');
    }
    response.set('Cache-Control', 'no-store');
    if (request.method === 'OPTIONS') {
      response.set('Access-Control-Allow-Methods', 'POST');
      response.set('Access-Control-Allow-Headers', 'Content-Type');
      response.status(204).send('');
      return;
    }
    if (request.method !== 'POST') {
      response.status(405).json({ok: false, error: 'method'});
      return;
    }
    const input = parseSignup(request.body);
    if ('error' in input) {
      response.status(400).json({ok: false, error: input.error});
      return;
    }

    const db = getFirestore();
    const configSnap = await db.doc('config/tester_program').get();
    const config = mergeProgram(DEFAULT_PROGRAM, configSnap.data() as ProgramConfig | undefined);
    const plan = planFor(config, input.app, input.platform);
    const ref = db.collection('tester_signups').doc(signupId(input));
    const now = Date.now();

    const previous = await ref.get();
    const attempts = (previous.get('attempts') as number[] | undefined) || [];
    if (overLimit(attempts, now)) {
      response.status(429).json({ok: false, error: 'too_many', redirect: plan.enabled ? plan.redirect : null});
      return;
    }
    const recent = [...attempts.filter((t) => now - t < DAY), now];

    let ios: string = 'skipped';
    let iosError: string | null = null;
    const before = previous.get('ios');
    const alreadyInvited = before === 'added' || before === 'already';
    if (alreadyInvited) {
      ios = before;
    } else if (input.platform === 'ios' && plan.enabled && plan.betaGroupId) {
      try {
        const token = ascToken({
          keyId: ASC_KEY_ID.value().trim(),
          issuerId: ASC_ISSUER_ID.value().trim(),
          p8: ASC_KEY_P8.value(),
        });
        ios = await addTestFlightTester(fetch as unknown as Fetch, token, plan.betaGroupId, input.email);
      } catch (error) {
        ios = 'failed';
        iosError = String((error as Error).message || error).slice(0, 300);
        logger.error('TestFlight invite failed', {app: input.app, error: iosError});
      }
    }

    await ref.set({
      email: input.email,
      app: input.app,
      platform: input.platform,
      lang: input.lang,
      ready: plan.enabled,
      next: plan.next,
      ios,
      iosError,
      attempts: recent,
      userAgent: (request.get('user-agent') || '').slice(0, 300),
      updatedAt: FieldValue.serverTimestamp(),
      ...(previous.exists ? {} : {createdAt: FieldValue.serverTimestamp()}),
    }, {merge: true});

    response.json({
      ok: true,
      ready: plan.enabled,
      next: plan.next,
      redirect: plan.enabled ? plan.redirect : null,
      ios,
    });
  },
);
