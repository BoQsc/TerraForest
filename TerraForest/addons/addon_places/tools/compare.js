// SPDX-License-Identifier: 0BSD
// Local review only. The authoring tool checks the original files and poses.
(() => {
 "use strict"
 const root = document.getElementById("place-comparison")
 const el = id => root.querySelector("#" + id)
 const source = el("comparison-data")
 const query = new URLSearchParams(location.search)
 const data = source ? JSON.parse(source.textContent) : {
  title:query.get("title"), family:query.get("family"), before:query.get("before"),
  views:query.getAll("view").map(item => item.split(","))
 }
 const stamp = /^[0-9]{8}T[0-9]{12}Z$/
 const name = /^[a-z][a-z0-9_]{0,39}$/
 if (!/^[a-z][a-z0-9_-]{0,62}$/.test(data.family || "") || !stamp.test(data.before) ||
     !data.title || !data.views.length || data.views.length>32 ||
     data.views.some(([key,id])=>!name.test(key) || !stamp.test(id)) ||
     new Set(data.views.map(row=>row[0])).size!==data.views.length) return
 const dir = id => new URL("../../../reports/" + data.family + "/" + id + "/",document.baseURI).href
 const before = dir(data.before)
 const shots = new Map()
 // The template is fixed. Titles and descriptions always enter as text.
 root.querySelector("footer").insertAdjacentHTML("beforebegin",`<div class="choices">
 <nav aria-label="Camera"></nav>
 <div class="modes" role="group" aria-label="Comparison">
  <button type="button" aria-pressed="true" id="pair">Side by side</button>
  <button type="button" aria-pressed="false" id="wipe">Slide to compare</button>
 </div>
</div>
<figure>
 <label class="under" id="legend" for="scrub" hidden><span>Before</span><output id="percent" for="scrub">50% / 50%</output><span>After</span></label>
 <div id="stage">
  <div class="photo" id="earlier"><span>Before</span><img id="old" width="1920" height="1080" alt=""></div>
  <div class="photo"><span>After</span><img id="new" width="1920" height="1080" alt=""></div>
  <input id="scrub" type="range" min="0" max="100" value="50" aria-label="Width of the before image" hidden>
 </div>
 <p role="alert" id="error" hidden>These captures are missing. Check the original and revised report folders listed in the comparison.</p>
 <figcaption>
  <span aria-live="polite" id="caption"></span>
  <span class="links"><a id="open-old">Before at 1080p</a><a id="open-new">After at 1080p</a><a id="open-pair">Full pair</a></span>
 </figcaption>
</figure>
`)
 if (!source) {
  document.title = data.title + " · Place comparison"
  root.querySelector("h1").textContent = data.title
  root.querySelector("footer p").textContent = "Earlier views from " + data.before + ". Camera poses and fields of view are matched by the comparison command."
 }
 for (const [angle,id,label,detail] of data.views) {
  const button = document.createElement("a")
  button.href = "#" + angle
  button.textContent = label || (angle[0].toUpperCase()+angle.slice(1)).replaceAll("_"," ")
  root.querySelector("nav").append(button)
  shots.set(angle,{dir:dir(id),caption:detail || (button.textContent+" · Revised view from "+id)})
 }
 function choose() {
  const key = location.hash.slice(1)
  const angle = shots.has(key) ? key : data.views[0][0]
  el("error").hidden = true
  for (const link of root.querySelectorAll("nav a")) {
   if (link.hash === "#" + angle) link.setAttribute("aria-current","location")
   else link.removeAttribute("aria-current")
  }
  const revision = shots.get(angle).dir
  for (const [id,label,dir] of [["old","Earlier",before],["new","Revised",revision]]) {
   const image = el(id)
   image.alt = label + " " + angle + " at " + data.title
   image.onerror = () => { el("error").hidden = false }
   image.src = dir + angle + ".jpg"
   el("open-" + id).href = image.src
  }
  el("open-pair").href = revision + angle + "_pair.jpg"
  el("caption").textContent = shots.get(angle).caption
 }
 function slide() {
  const p = el("scrub").valueAsNumber
  el("stage").style.setProperty("--split",p + "%")
  el("percent").textContent = p + "% / " + (100 - p) + "%"
  el("scrub").setAttribute("aria-valuetext",p + " percent before, " + (100 - p) + " percent after")
 }
 function setMode(wipe) {
  el("stage").classList.toggle("wipe",wipe)
  el("pair").setAttribute("aria-pressed",String(!wipe))
  el("wipe").setAttribute("aria-pressed",String(wipe))
  el("scrub").hidden = el("legend").hidden = !wipe
  slide()
 }
 el("scrub").addEventListener("input",slide)
 el("pair").addEventListener("click",() => setMode(false))
 el("wipe").addEventListener("click",() => setMode(true))
 window.addEventListener("hashchange",choose)
 choose()
})()
