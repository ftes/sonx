function compileSheets() {
  // The browser bundle registers its global on window, even in a worker.
  self.window = self;
  const cdn = "https://cdn.jsdelivr.net/npm/@myriaddreamin/";
  const engine = import(cdn + "typst.ts@0.7.0/dist/esm/contrib/all-in-one-lite.bundle.js")
    .then(({ $typst }) => {
      $typst.setCompilerInitOptions({
        getModule: () => cdn + "typst-ts-web-compiler@0.7.0/pkg/typst_ts_web_compiler_bg.wasm"
      });
      $typst.setRendererInitOptions({
        getModule: () => cdn + "typst-ts-renderer@0.7.0/pkg/typst_ts_renderer_bg.wasm"
      });
      return $typst;
    });

  self.onmessage = async ({ data: mainContent }) => {
    try {
      const typst = await engine;
      // A standalone SVG image needs no HTML viewer scripts.
      const svg = await typst.svg({
        mainContent,
        data_selection: { body: true, defs: true, css: true, js: false }
      });
      const pdf = await typst.pdf({ mainContent });
      if (!svg || !pdf?.length) throw new Error("Open “View source” and select Typst to check the source.");
      self.postMessage({ svg, pdf });
    } catch (error) {
      self.postMessage({ error: String(error) });
    }
  };
}

export function init(ctx, { examples, css }) {
  ctx.root.innerHTML = `
    <style>
      .room {font:14px/1.5 system-ui;color:#173c3e;background:#f4f7f6;
             border:1px solid #d5e0de;border-radius:14px;padding:14px}
      .room * {box-sizing:border-box;min-width:0}
      .row {display:flex;align-items:center;gap:10px;flex-wrap:wrap}
      .panes {display:grid;grid-template-columns:repeat(auto-fit,minmax(min(270px,100%),1fr));
              gap:14px;margin:12px 0}
      .room :is(button,select,a) {font:inherit;color:inherit;background:white;
        border:1px solid #c6d6d3;border-radius:7px;padding:5px 9px;cursor:pointer}
      .room a {background:#155e63;color:white;text-decoration:none;margin-left:auto}
      .room input {accent-color:#14746c;vertical-align:middle}
      .room input[type=range] {flex:1;min-width:90px}
      .room :is(textarea,pre) {font:13px/1.55 ui-monospace,monospace;width:100%;
        background:white;color:#183335;border:1px solid #d5e0de;border-radius:8px;
        padding:12px;overflow:auto;margin:0}
      .room textarea {resize:vertical;height:342px;display:block;white-space:pre}
      .paper {background:#e2ebe9;border-radius:8px;padding:10px;max-height:342px;
              overflow:auto;min-height:80px}
      .paper img {width:min(100%,340px);background:white;box-shadow:0 2px 6px #173c3e26}
      .paper img:not([hidden]) {display:block;margin:auto}
      .paper iframe {width:100%;height:315px;border:0;background:white}
      .expanded iframe {height:615px}
      .expanded .paper {max-height:650px;grid-column:1/-1}
      .expanded img {width:min(100%,680px)}
      .expanded textarea {height:140px}
      .room summary {cursor:pointer;font-weight:600}
      .room pre {max-height:260px;white-space:pre-wrap;overflow-wrap:anywhere}
      .room details select {margin:8px 0}
      .room output {font-weight:650;overflow-wrap:anywhere}
      .room [role=status] {font-size:12px;overflow-wrap:anywhere}
    </style>
    <div class="room">
      <div class="row">
        <select aria-label="Input format">
          <option>ChordPro</option><option>Chords over words</option><option>Ultimate Guitar</option>
        </select>
        <label for="shift">Transpose (semitones): <b>+2</b></label>
        <input id="shift" type="range" min="-6" max="6" value="2">
        <label><input type="checkbox" checked> Guitar diagrams</label>
      </div>
      <div class="panes">
        <textarea spellcheck="false" aria-label="Original song"></textarea>
        <div class="paper">
          <img hidden alt="Chord sheet at the selected transposition">
          <iframe hidden sandbox title="HTML chord sheet"></iframe>
        </div>
      </div>
      <output></output>
      <div class="row" style="margin:10px 0">
        <select id="preview" aria-label="Preview format">
          <option>Typst</option><option>HTML</option>
        </select>
        <button type="button" aria-expanded="false">Expand preview</button>
        <span role="status">Loading Typst…</span>
        <a hidden download="song.pdf">Download PDF</a>
      </div>
      <details>
        <summary>View source</summary>
        <select aria-label="Output format"></select>
        <pre></pre>
      </details>
    </div>`;
  const get = selector => ctx.root.querySelector(selector);
  const status = get("span"), image = get("img"), link = get("a");
  const input = get("textarea"), format = get("select"), shift = get("#shift");
  const output = get("details select"), diagrams = get("input[type=checkbox]");
  const preview = get("#preview"), html = get("iframe");
  let ready = false;
  function showPreview() {
    image.hidden = !ready || preview.value !== "Typst";
    html.hidden = !html.srcdoc || preview.value !== "HTML";
  }
  preview.onchange = showPreview;
  get("button").onclick = event => {
    const expanded = get(".panes").classList.toggle("expanded");
    event.target.textContent = expanded ? "Compact preview" : "Expand preview";
    event.target.setAttribute("aria-expanded", expanded);
  };

  let id = 0, timer;
  function update(delay = 0) {
    id++;
    clearTimeout(timer);
    const steps = Number(shift.value);
    get("b").textContent = steps > 0 ? "+" + steps : steps;
    link.hidden = true;
    status.textContent = "Updating…";
    timer = setTimeout(() => ctx.pushEvent("arrange", {
      id, format: format.selectedIndex, song: input.value, shift: steps, diagrams: diagrams.checked
    }), delay);
  }
  format.onchange = () => {
    input.value = examples[format.selectedIndex];
    update();
  };
  input.oninput = () => {
    examples[format.selectedIndex] = input.value;
    update(300);
  };
  shift.oninput = () => update(90);
  diagrams.onchange = () => update();

  image.onerror = () => {
    status.textContent = "Preview unavailable. You can still download the PDF.";
  };
  const script = new Blob([`(${compileSheets.toString()})()`], { type: "text/javascript" });
  const url = URL.createObjectURL(script);
  const worker = new Worker(url, { type: "module" });
  URL.revokeObjectURL(url);

  // Only one compilation at a time. Keep just the newest pending edit.
  let compiling, pending;
  function compile(sheet) {
    pending = null;
    compiling = sheet.id;
    status.textContent = image.src ? "Updating…" : "Loading Typst…";
    worker.postMessage(sheet.exports.Typst);
  }

  worker.onmessage = ({ data }) => {
    const completed = compiling;
    compiling = null;
    if (pending?.id === id) return compile(pending);
    if (completed !== id) return;
    if (data.error) {
      ready = false;
      showPreview();
      status.textContent = "Typst: " + data.error;
      return;
    }
    URL.revokeObjectURL(image.src);
    URL.revokeObjectURL(link.href);
    image.src = URL.createObjectURL(new Blob([data.svg], { type: "image/svg+xml" }));
    link.href = URL.createObjectURL(new Blob([data.pdf], { type: "application/pdf" }));
    ready = true;
    link.hidden = false;
    showPreview();
    status.textContent = "PDF ready";
  };
  worker.onerror = () => {
    status.textContent = "Could not start Typst. Check your connection and rerun the cell.";
  };
  ctx.handleEvent("sheet", sheet => {
    if (sheet.id !== id) return;
    get("output").textContent = sheet.summary || "";
    html.srcdoc = sheet.error ? "" : `<style>${css}
      body { font: 16px/1.4 Georgia, serif; color:#173c3e; margin:18px }
      .lyrics { white-space:pre }
      .chord { color:#126962; font-weight:bold }
      h1,h3 { margin:0 0 6px }
    </style>${sheet.exports["HTML (div)"]}`;
    ready = false;
    showPreview();
    const previous = output.value;
    output.replaceChildren(...Object.keys(sheet.exports || {}).map(name => new Option(name, name)));
    if (sheet.exports?.[previous]) output.value = previous;
    output.onchange = () => get("pre").textContent = sheet.exports?.[output.value] || "";
    output.onchange();
    if (sheet.error) {
      status.textContent = sheet.error;
    } else if (compiling) {
      pending = sheet;
    } else {
      compile(sheet);
    }
  });
  format.onchange();
}
