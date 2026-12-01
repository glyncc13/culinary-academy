export function recipeCosting({purchaseGrams, usableGrams, purchasePence, usedGrams, otherPence, portions}) {
  const values = [purchaseGrams, usableGrams, purchasePence, usedGrams, otherPence, portions];
  if (!values.every(value => Number.isSafeInteger(value) && value >= 0 && value <= 10_000_000) ||
      !purchaseGrams || !usableGrams || !usedGrams || !portions ||
      usableGrams > purchaseGrams || usedGrams > usableGrams) {
    throw new RangeError('Enter whole values. Usable weight cannot exceed purchase weight and recipe weight cannot exceed usable weight.');
  }
  const ingredientPence = purchasePence * usedGrams / usableGrams;
  const batchPence = ingredientPence + otherPence;
  return {
    yieldPercent: usableGrams / purchaseGrams * 100,
    usableKgPence: purchasePence * 1000 / usableGrams,
    batchPence,
    portionPence: batchPence / portions,
  };
}

export function renderRecipeCosting(parent) {
  function add(target, tag, text) {
    const node = document.createElement(tag);
    if (text) node.textContent = text;
    target.append(node);
    return node;
  }
  const form = add(parent, 'form');
  const group = add(form, 'fieldset');
  add(group, 'legend', 'Recipe costing calculator');
  add(group, 'p', 'Use whole grams and pence. Example: £6 is 600 pence. Change the usable weight or saleable portions and compare the result.');
  const fields = {};
  for (const [key, label, initial, min] of [
    ['purchaseGrams', 'Purchased weight (g)', 2000, 1],
    ['usableGrams', 'Usable weight (g)', 1500, 1],
    ['purchasePence', 'Purchase cost (pence)', 600, 0],
    ['usedGrams', 'Usable weight in this recipe (g)', 1200, 1],
    ['otherPence', 'Cost of other ingredients and garnish (pence)', 480, 0],
    ['portions', 'Saleable portions', 8, 1],
  ]) {
    const input = add(add(group, 'label', label), 'input');
    input.type = 'number';
    input.required = true;
    input.min = String(min);
    input.max = '10000000';
    input.step = '1';
    input.value = String(initial);
    fields[key] = input;
  }
  const calculate = add(group, 'button', 'Calculate recipe cost');
  calculate.type = 'submit';
  const result = add(group, 'p');
  result.setAttribute('role', 'status');
  form.addEventListener('input', () => { result.textContent = ''; });
  const pounds = pence => '£' + (pence / 100).toFixed(2);
  form.onsubmit = event => {
    event.preventDefault();
    try {
      const cost = recipeCosting(Object.fromEntries(Object.entries(fields).map(([key, field]) => [key, field.valueAsNumber])));
      result.textContent = 'Yield: ' + cost.yieldPercent.toFixed(1) + '% · Usable ingredient: ' +
        pounds(cost.usableKgPence) + ' per kg · Batch cost: ' + pounds(cost.batchPence) +
        ' · Cost per saleable portion: ' + pounds(cost.portionPence);
    } catch (error) {
      result.textContent = error.message;
    }
  };
}
