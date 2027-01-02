const limpar = t => t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
const itens = [...document.querySelectorAll("[data-texto]")].map(li => [li, limpar(li.dataset.texto)]);
document.getElementById("busca").addEventListener("input", e => {
  const termo = limpar(e.target.value.trim());
  let achou = false;
  for (const [li, texto] of itens) { li.hidden = !texto.includes(termo); achou ||= !li.hidden; }
  for (const s of document.querySelectorAll(".painel")) s.hidden = !s.querySelector("li:not([hidden])");
  document.getElementById("vazio").hidden = achou;
});
