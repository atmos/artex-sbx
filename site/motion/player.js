"use strict";

// Each scene supplies a diagram, chapters, and shots. A shot can change the
// active route or decision inside a chapter without replacing its caption.
function playScene({ duration, chapters, terminal, routes, shots }) {
  const byId = id => document.getElementById(id);
  const svg = byId("dia");
  const stage = svg.parentElement;
  const play = byId("play");
  const scrub = byId("scrub");
  const term = byId("term");
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  const full = { x: 0, y: 0, width: 1200, height: 470 };
  const clamp = x => Math.max(0, Math.min(1, x));
  const ease = x => x * x * (3 - 2 * x);
  const clock = t => Math.floor(t / 60) + ":" + String(Math.floor(t % 60)).padStart(2, "0");

  stage.insertAdjacentHTML("afterbegin", `
    <div class="guide">
      <div class="flow"><span class="signal"></span><span class="path"></span></div>
      <div class="views" role="group" aria-label="Camera">
        <button id="focus" type="button" aria-pressed="true">
          <svg viewBox="0 0 20 20" aria-hidden="true"><path d="M2 7V2H7 M13 2H18V7 M18 13V18H13 M7 18H2V13"/><circle cx="10" cy="10" r="3"/></svg>
          Focus
        </button>
        <button id="overview" type="button" aria-pressed="false">
          <svg viewBox="0 0 20 20" aria-hidden="true"><path d="M2 3H18V17H2Z M8 3V17 M8 10H18"/></svg>
          Overview
        </button>
      </div>
    </div>`);
  const signal = stage.querySelector(".signal");
  const pathLabel = stage.querySelector(".path");
  const timeline = document.createElement("div");
  timeline.className = "timeline";
  scrub.before(timeline);
  timeline.append(scrub);
  for (const [start] of chapters.slice(1)) {
    const tick = document.createElement("span");
    tick.style.left = 100 * start / duration + "%";
    timeline.append(tick);
  }
  const parts = new Map();
  for (const el of svg.querySelectorAll("[data-f]")) {
    // Use the box itself so outgoing wires don't pull the camera off center.
    const box = el.querySelector("rect") || el;
    parts.set(el.dataset.f, { el, box, bounds: box.getBBox() });
  }

  const names = {
    start: "artex-sbx up", folder: "State directory", "f-env": "artex.env", "f-allow": "allow-list",
    "f-pol": "guest.nft", "f-names": "Host DNS", env: "Guest .env", hosts: "/etc/hosts",
    guest: "Guest", docker: "Docker", artex: "ARTEX", pg: "PostgreSQL", runner: "Runner",
    task: "Task 7", worker: "Worker", proxy: "Egress proxy", browser: "Browser",
    eth: "eth0", tap: "artex0", gate: "Firewall", host: "Host services", model: "Model gateway",
    web: "Public web", cf: "Cloudflare", fly: "fly.io"
  };
  const context = ["guest", "folder", "docker", "task", "host-frame", "outside"];
  for (const shot of shots) {
    shot.nodes = shot.show.split(" ");
    shot.flow = shot.flow || shot.nodes.map(id => names[id]).join(" → ");
    shot.key = shot.key || shot.nodes.at(-1);
    shot.route = shot.path && routes[shot.path];
  }

  // Measure in SVG coordinates. The same shot fits tall phones and wide screens.
  let aspect, stageWidth;
  function fit(ids) {
    if (ids === "all") return full;
    const boxes = ids.split(" ").map(id => parts.get(id).bounds);
    const left = Math.min(...boxes.map(b => b.x));
    const right = Math.max(...boxes.map(b => b.x + b.width));
    const top = Math.min(...boxes.map(b => b.y));
    const bottom = Math.max(...boxes.map(b => b.y + b.height));
    const width = Math.max(280, Math.min(420, stageWidth / 3), right - left + 44, (bottom - top + 36) * aspect);
    const height = width / aspect;
    if (width >= full.width && height >= full.height) return full;
    return { x: (left + right - width) / 2, y: (top + bottom - height) / 2, width, height };
  }

  function blend(a, b, progress) {
    const f = ease(clamp(progress));
    const frame = {};
    for (const k of Object.keys(full)) frame[k] = a[k] + (b[k] - a[k]) * f;
    return frame;
  }

  let overview = false, frame, previous, shot, chapter = -1;
  function camera(t) {
    let target = shot.frame;
    if (overview) target = full;
    else if (shot.pan && !reduced.matches) {
      const [start, end] = shot.moves[0];
      target = blend(shot.from, shot.to, (t - start) / (end - start));
    }
    frame = previous ? blend(previous, target, (t - shot.at) / 0.85) : target;
    const view = [frame.x, frame.y, frame.width, frame.height].map(n => n.toFixed(2)).join(" ");
    if (svg.getAttribute("viewBox") !== view) svg.setAttribute("viewBox", view);
  }

  const route = byId("route");
  const endMark = byId("end-mark");
  const packet = byId("packet");
  const corners = byId("corners");
  let length, subject, returning;
  function describe() {
    const steps = shot.flow.split(" → ");
    if (returning) steps.reverse();
    pathLabel.replaceChildren();
    for (const [i, step] of steps.entries()) {
      if (i) pathLabel.append(" → ");
      const node = document.createElement("span");
      node.textContent = step;
      if (step === names[subject]) node.className = "current";
      pathLabel.append(node);
    }
  }

  function mark(id) {
    if (subject === id) return;
    if (subject) parts.get(subject).box.classList.remove("primary");
    subject = id;
    describe();
    const {box, bounds} = parts.get(id);
    box.classList.add("primary");
    const {x, y, width, height} = bounds;
    const left = x - 4, right = x + width + 4, top = y - 4, bottom = y + height + 4;
    corners.setAttribute("d", `M${left} ${top+9}v-9h9 M${right-9} ${top}h9v9 M${right} ${bottom-9}v9h-9 M${left+9} ${bottom}h-9v-9`);
  }

  function highlight() {
    signal.textContent = shot.label;
    stage.dataset.kind = shot.kind;
    for (const [id, {el}] of parts) {
      const inactive = !overview && !shot.nodes.includes(id);
      el.classList.toggle("dim", inactive && !context.includes(id));
      el.classList.toggle("context", inactive && context.includes(id));
    }
    returning = false;
    if (subject === shot.key) describe();
    else mark(shot.key);
    route.style.display = endMark.style.display = shot.route ? "" : "none";
    if (shot.route) drawRoute();
  }

  function drawRoute() {
    const points = !!shot.reverse !== returning ? shot.route.slice().reverse() : shot.route;
    route.setAttribute("points", points.join(" "));
    length = route.getTotalLength();
    const [ex, ey] = points.at(-1), [px, py] = points.at(-2);
    const angle = Math.atan2(ey - py, ex - px) * 180 / Math.PI;
    endMark.setAttribute("transform", `translate(${ex} ${ey}) rotate(${angle})`);
    const stop = shot.kind === "deny";
    endMark.setAttribute("class", stop ? "stop" : "arrow");
    endMark.setAttribute("d", stop ? "M-5 -5L5 5M-5 5L5 -5" : "M-13 -4L-6 0L-13 4");
  }

  function movePacket(t) {
    const move = shot.moves?.find(([start, end]) => start <= t && t < end);
    packet.style.display = move ? "" : "none";
    if (!shot.route) return;
    const reply = !!move?.[2];
    if (reply !== returning) {
      returning = reply;
      describe();
      drawRoute();
    }
    if (!move && !shot.pan) return;
    const [start, end] = move || shot.moves[0];
    const p = route.getPointAtLength(length * clamp((t - start) / (end - start)));
    packet.setAttribute("transform", `translate(${p.x} ${p.y})`);
    // During a pan, pass the brackets from the sender to the firewall and
    // then to the recipient. Only mark nodes that fit completely on screen.
    if (shot.pan && !reduced.matches) {
      let nearest = Infinity;
      let key = shot.key;
      for (const id of shot.nodes) {
        const {x, y, width, height} = parts.get(id).bounds;
        if (id === "tap" || x < frame.x + 5 || x + width > frame.x + frame.width - 5 ||
            y < frame.y + 5 || y + height > frame.y + frame.height - 5) continue;
        const distance = Math.hypot(x + width / 2 - p.x, y + height / 2 - p.y);
        if (distance < nearest) { nearest = distance; key = id; }
      }
      mark(key);
    }
  }

  // File contents, services and policy state are independent of camera mode.
  const changes = Array.from(svg.querySelectorAll("[data-on], [data-cls]"), el => {
    const [cls, times] = el.dataset.cls ? el.dataset.cls.split(":") : ["on", el.dataset.on];
    const ranges = times.split(" ").map(range => {
      const [a, b] = range.split("-");
      return [+a, b ? +b : Infinity];
    });
    return {el, cls, ranges};
  });

  for (const line of terminal) {
    line.el = document.createElement("div");
    if (line.html) line.el.innerHTML = line.html;
    term.append(line.el);
  }
  function print(t) {
    let changed = false;
    for (const [i, line] of terminal.entries()) {
      const visible = t >= line.t;
      if (line.visible !== visible) {
        line.el.classList.toggle("on", visible);
        line.visible = visible;
        changed = true;
      }
      if (!visible || line.cmd === undefined) continue;
      const n = Math.floor(clamp((t - line.t - .2) / Math.max(.01, line.t1 - line.t - .2)) * line.cmd.length);
      const cursor = t < (terminal[i+1]?.t ?? Infinity) && (t < line.t1 + .3 || i === terminal.length - 1);
      if (line.n !== n || line.cursor !== cursor) {
        line.el.innerHTML = '$ <span class="cmd"></span>' + (cursor ? '<span class="cur"></span>' : '');
        line.el.querySelector(".cmd").textContent = line.cmd.slice(0, n);
        line.n = n;
        line.cursor = cursor;
        changed = true;
      }
    }
    if (changed) term.scrollTop = term.scrollHeight;
  }

  let playing = false, speed = 1, last, request;
  let t = reduced.matches ? duration : 0;
  function render(cut = false) {
    const index = chapters.findLastIndex(([start]) => start <= t);
    if (chapter !== index) {
      chapter = index;
      byId("step").textContent = `Step ${chapter + 1} of ${chapters.length}`;
      byId("caph").textContent = chapters[chapter][1];
      byId("capp").textContent = chapters[chapter][2];
    }
    const next = shots.findLast(s => s.at <= t);
    if (next !== shot || cut) {
      previous = cut || reduced.matches || overview ? null : frame;
      shot = next;
      highlight();
    }
    for (const {el, cls, ranges} of changes) {
      el.classList.toggle(cls, ranges.some(([a, b]) => a <= t && t < b));
    }
    camera(t);
    movePacket(t);
    print(t);
    scrub.value = t;
    scrub.style.setProperty("--position", 100 * t / duration + "%");
    const time = clock(t) + " / " + clock(duration);
    if (byId("time").textContent !== time || cut) {
      byId("time").textContent = time;
      scrub.setAttribute("aria-valuetext", clock(t) + " · " + chapters[chapter][1]);
    }
    const action = playing ? "Pause" : t === duration ? "Replay" : "Play";
    if (play.textContent !== action) play.textContent = action;
  }

  function resize() {
    // A hidden document can briefly report a zero-sized viewport.
    stageWidth = svg.clientWidth || full.width;
    aspect = stageWidth / (svg.clientHeight || full.height);
    for (const s of shots) {
      s.frame = fit(s.view || s.show);
      if (s.pan) {
        const views = stageWidth < 600 ? [s.nodes[0] + " eth", "gate " + s.nodes.at(-1)] : s.pan;
        [s.from, s.to] = views.map(fit);
      }
    }
    // Reserve space for the longest caption so controls stay under the pointer.
    const cap = byId("caph").parentElement;
    const sample = cap.cloneNode(true);
    sample.querySelector("#step").textContent = `Step ${chapters.length} of ${chapters.length}`;
    sample.removeAttribute("aria-live");
    sample.style.cssText = `position:absolute; visibility:hidden; width:${cap.clientWidth}px`;
    cap.after(sample);
    let height = 0;
    for (const [, title, description] of chapters) {
      sample.querySelector("h1").textContent = title;
      sample.querySelector("p").textContent = description;
      height = Math.max(height, sample.getBoundingClientRect().height);
    }
    sample.remove();
    cap.style.minHeight = Math.ceil(height) + "px";
    render(true);
  }

  function setOverview(value) {
    overview = value;
    byId("focus").setAttribute("aria-pressed", !value);
    byId("overview").setAttribute("aria-pressed", value);
    render(true);
  }
  byId("focus").onclick = () => setOverview(false);
  byId("overview").onclick = () => setOverview(true);

  function tick(now) {
    t = Math.min(duration, t + Math.max(0, Math.min(.1, (now - last) / 1000)) * speed);
    last = now;
    if (t === duration) setPlaying(false);
    else {
      render();
      request = requestAnimationFrame(tick);
    }
  }
  function setPlaying(value) {
    playing = value;
    stage.classList.toggle("playing", playing);
    cancelAnimationFrame(request);
    if (playing) {
      last = performance.now();
      request = requestAnimationFrame(tick);
    }
    render();
  }
  function seek(value) {
    t = Math.max(0, Math.min(duration, value));
    if (playing && t === duration) setPlaying(false);
    render(true);
  }
  function step(dir) {
    if (dir > 0) seek(chapters[chapter + 1]?.[0] ?? duration);
    else seek(t - chapters[chapter][0] > .8 || !chapter ? chapters[chapter][0] : chapters[chapter - 1][0]);
  }

  scrub.max = duration;
  scrub.oninput = () => seek(scrub.valueAsNumber);
  play.onclick = () => {
    if (t === duration) seek(0);
    setPlaying(!playing);
  };
  byId("prev").onclick = () => step(-1);
  byId("next").onclick = () => step(1);
  byId("speed").onclick = () => {
    speed = speed === 1 ? 2 : speed === 2 ? .5 : 1;
    byId("speed").textContent = (speed === .5 ? "½" : speed) + "×";
  };
  document.addEventListener("keydown", e => {
    if (e.target === scrub || e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.key === " " && !e.target.closest("button")) { e.preventDefault(); play.click(); }
    if (e.key === "ArrowRight") { e.preventDefault(); step(1); }
    if (e.key === "ArrowLeft") { e.preventDefault(); step(-1); }
  });
  reduced.onchange = () => {
    if (reduced.matches) setPlaying(false);
    render(true);
  };
  resize();
  new ResizeObserver(resize).observe(svg);
  setPlaying(!reduced.matches);
}
