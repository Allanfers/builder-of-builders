const limpar = t => t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
const itens = [...document.querySelectorAll("[data-texto]")].map(li => [li, limpar(li.dataset.texto)]);
const busca = document.getElementById("busca"), filtros = [...document.querySelectorAll("[data-filtro]")];
let tecnologia = "";
function filtrar() {
  const termo = limpar(busca.value.trim());
  for (const [li, texto] of itens) li.hidden = !texto.includes(termo);
  let achou = false;
  for (const s of document.querySelectorAll(".tecnologia")) {
    s.hidden = (tecnologia && s.dataset.tecnologia !== tecnologia) || !s.querySelector("li:not([hidden])");
    achou ||= !s.hidden;
  }
  document.getElementById("vazio").hidden = achou;
}
busca.addEventListener("input", filtrar);
for (const b of filtros) b.addEventListener("click", () => {
  tecnologia = b.dataset.filtro;
  for (const x of filtros) x.setAttribute("aria-pressed", x === b);
  filtrar();
});
filtrar();
