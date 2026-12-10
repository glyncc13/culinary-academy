const { billingEnabled, stripeClient, json, currentUser, site, billingCustomer, billingError } = require('./_shared');

exports.handler = async event => {
  if (event.httpMethod !== 'POST') return json(405, { error: 'Method not allowed' });
  if (!billingEnabled()) return json(404, { error: 'Test billing is disabled.' });
  try {
    const user = await currentUser(event);
    const customer = await billingCustomer(user.id);
    if (!customer) return json(404, { error: 'No billing account found.' });
    const session = await stripeClient().billingPortal.sessions.create({ customer, return_url: `${site()}/` });
    return json(200, { url: session.url });
  } catch (error) {
    return billingError(error, 'Unable to open billing portal.');
  }
};
