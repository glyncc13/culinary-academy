const { billingEnabled, stripeClient, db, json, currentUser, site, billingCustomer, billingError } = require('./_shared');

exports.handler = async event => {
  if (event.httpMethod === 'GET') return json(200, { enabled: billingEnabled() });
  if (event.httpMethod !== 'POST') return json(405, { error: 'Method not allowed' });
  if (!billingEnabled()) return json(404, { error: 'Test billing is disabled.' });
  try {
    const user = await currentUser(event);
    const origin = site();
    const stripe = stripeClient();
    const priceId = process.env.STRIPE_MONTHLY_PRICE_ID;
    const price = await stripe.prices.retrieve(priceId);
    if (!price.active || price.livemode || price.currency !== 'gbp' || price.unit_amount !== 1499
      || price.recurring?.interval !== 'month' || price.recurring.interval_count !== 1
      || price.recurring.usage_type !== 'licensed') {
      throw new Error('Invalid monthly test price');
    }

    let customerId = await billingCustomer(user.id);
    if (!customerId) {
      const customer = await stripe.customers.create({
        metadata: { supabase_user_id: user.id },
      }, { idempotencyKey: `culinary-customer:${user.id}` });
      await db('billing_customers?on_conflict=user_id', {
        method: 'POST',
        headers: { Prefer: 'resolution=ignore-duplicates' },
        body: JSON.stringify({ user_id: user.id, stripe_customer_id: customer.id }),
      });
      customerId = await billingCustomer(user.id);
      if (!customerId) throw new Error('Customer mapping unavailable');
    }

    for await (const subscription of stripe.subscriptions.list({ customer: customerId, status: 'all' })) {
      if (!['canceled', 'incomplete_expired'].includes(subscription.status)) {
        return json(409, { error: 'A subscription already exists. Open Manage billing to make changes.' });
      }
    }
    const open = await stripe.checkout.sessions.list({ customer: customerId, status: 'open' });
    const pending = open.data.find(session => session.mode === 'subscription' && session.url);
    if (pending) return json(200, { url: pending.url });

    const session = await stripe.checkout.sessions.create({
      mode: 'subscription',
      customer: customerId,
      line_items: [{ price: priceId, quantity: 1 }],
      client_reference_id: user.id,
      success_url: `${origin}/?billing=success`,
      cancel_url: `${origin}/?billing=cancelled`,
    }, { idempotencyKey: `culinary-checkout:${customerId}:${priceId}:${Math.floor(Date.now() / 60000)}` });
    return json(200, { url: session.url });
  } catch (error) {
    return billingError(error, 'Unable to start checkout.');
  }
};
