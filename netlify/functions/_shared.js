const Stripe = require('stripe');
const json = (statusCode, value) => ({
  statusCode,
  headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  body: JSON.stringify(value),
});

function billingEnabled() {
  return process.env.ENABLE_TEST_BILLING === 'true'
    && /^(sk|rk)_test_.+$/.test(process.env.STRIPE_SECRET_KEY || '');
}

function stripeClient() {
  return new Stripe(process.env.STRIPE_SECRET_KEY);
}

function base() {
  return process.env.SUPABASE_URL.replace(/\/$/, '');
}

async function db(path, options = {}) {
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  const headers = { apikey: key, 'Content-Type': 'application/json' };
  if (!key.startsWith('sb_secret_')) headers.Authorization = `Bearer ${key}`;
  const response = await fetch(`${base()}/rest/v1/${path}`, {
    ...options,
    headers: { ...headers, ...options.headers },
  });
  if (!response.ok) throw new Error(`Supabase database request failed (${response.status})`);
  const raw = await response.text();
  return raw ? JSON.parse(raw) : null;
}

class SignInRequired extends Error {}

async function currentUser(event) {
  const bearer = event.headers?.authorization || event.headers?.Authorization || '';
  const token = /^Bearer (.+)$/i.exec(bearer)?.[1];
  if (!token) throw new SignInRequired();
  const response = await fetch(`${base()}/auth/v1/user`, {
    headers: { apikey: process.env.SUPABASE_ANON_KEY, Authorization: `Bearer ${token}` },
  });
  if ([401, 403].includes(response.status)) throw new SignInRequired();
  if (!response.ok) throw new Error(`Supabase authentication request failed (${response.status})`);
  return response.json();
}

function site() {
  const url = new URL(process.env.SITE_URL);
  if (url.protocol !== 'https:' && !(url.protocol === 'http:' && url.hostname === 'localhost')) {
    throw new Error('Invalid SITE_URL');
  }
  return url.origin;
}

async function billingCustomer(userId) {
  const rows = await db(`billing_customers?user_id=eq.${encodeURIComponent(userId)}&select=stripe_customer_id`);
  return rows[0]?.stripe_customer_id;
}

function billingError(error, message) {
  if (error instanceof SignInRequired) return json(401, { error: 'Sign in again to use billing.' });
  console.error(message, error.type || error.name, error.code || '');
  return json(500, { error: message });
}

module.exports = { billingEnabled, stripeClient, db, json, currentUser, site, billingCustomer, billingError };
