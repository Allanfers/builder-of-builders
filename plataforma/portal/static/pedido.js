// Dá cor ao JSON e acompanha o pedido sem recarregar a página. Sem JavaScript, a página se recarrega sozinha.
function colorir() {
  for (const pre of document.querySelectorAll("pre.json")) {
    const partes = pre.textContent.split(/("(?:\\.|[^"\\])*"(?:\s*:)?|\b(?:true|false|null)\b|-?\b\d+(?:\.\d+)?\b)/);
    pre.replaceChildren(...partes.map((t, i) => {
      if (i % 2 === 0) return t;
      const s = document.createElement("span");
      s.className = t.endsWith(":") ? "chave" : t.startsWith('"') ? "texto" : "valor";
      s.textContent = t;
      return s;
    }));
  }
}
async function acompanhar() {
  const atual = document.querySelector("[data-aberto]");
  if (!atual) return;
  try {
    const r = await fetch(location.href, { cache: "no-store" });
    if (r.ok) {
      const pagina = new DOMParser().parseFromString(await r.text(), "text/html"), nova = pagina.querySelector(".pedido");
      const html = nova?.outerHTML;
      if (nova && html !== antes) {
        // Quem estava lendo os valores continua lendo: o que estava aberto segue aberto.
        const abertos = [...atual.querySelectorAll("details")].map(d => d.open);
        nova.querySelectorAll("details").forEach((d, i) => { d.open = abertos[i] ?? d.open; });
        atual.replaceWith(nova);
        document.querySelector(".lateral nav").replaceWith(pagina.querySelector(".lateral nav"));
        colorir();
        antes = html;
      }
    }
  } catch { /* o portal caiu ou reiniciou: tenta de novo */ }
  setTimeout(acompanhar, 4000);
}
let antes = document.querySelector(".pedido").outerHTML;
colorir();
setTimeout(acompanhar, 4000);
