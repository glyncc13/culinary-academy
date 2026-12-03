const kitchenPass = document.querySelector('#kitchen-pass');
const kitchenTickets = [
  {
    name: 'Prep before service',
    briefing: 'Service starts in 20 minutes. The prep list still shows an unfinished garnish for one of the first bookings.',
    choices: [
      ['Check the first tickets and agree the priority with the section lead', 'Correct. Use likely demand and readiness to set the priority, then confirm who will finish the garnish.'],
      ['Work through the prep list in the order it was written', 'Review the priority. The first tickets and any shared prep dependencies matter more than the order on the list.'],
      ['Wait for the first order before starting the garnish', 'Review the timing. Flag the unfinished work before service so the section lead can assign it.'],
    ],
  },
  {
    name: 'Send the table together',
    briefing: 'Three dishes for a four-top are ready. The fourth is delayed and the pass has not agreed a new pickup time.',
    choices: [
      ['Send all three ready dishes without checking with the pass', 'Check with the pass first. A coordinated release gives the team a chance to explain or manage the delay.'],
      ['Confirm the delay with the pass and agree the revised pickup', 'Correct. The pass can manage the ready dishes, confirm timing on the fourth, and brief the runner before releasing.'],
      ['Substitute a similar dish so the table can be sent together', 'Hold the pickup. A substitution needs to be agreed and checked before it goes to a guest.'],
    ],
  },
];
const ticketSelect = kitchenPass.querySelector('select');
const ticketBriefing = kitchenPass.querySelector('.ticket-briefing');
const ticketChoices = kitchenPass.querySelector('.ticket-choices');
const ticketFeedback = kitchenPass.querySelector('[role="status"]');

function renderKitchenTicket() {
  const ticket = kitchenTickets[Number(ticketSelect.value)];
  ticketBriefing.textContent = ticket.briefing;
  ticketChoices.replaceChildren();
  ticketFeedback.textContent = '';
  for (const [label, feedback] of ticket.choices) {
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = label;
    button.setAttribute('aria-pressed', 'false');
    button.onclick = () => {
      for (const choice of ticketChoices.querySelectorAll('button')) {
        choice.setAttribute('aria-pressed', String(choice === button));
      }
      ticketFeedback.textContent = feedback;
    };
    ticketChoices.append(button);
  }
}

kitchenTickets.forEach(({name}, index) => ticketSelect.add(new Option(name, index)));
ticketSelect.addEventListener('change', renderKitchenTicket);
kitchenPass.querySelector('.reset-ticket').onclick = renderKitchenTicket;
renderKitchenTicket();
