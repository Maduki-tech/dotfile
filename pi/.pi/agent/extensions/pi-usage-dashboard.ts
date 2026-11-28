import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { appendFile, mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const AGENT_DIR = join(homedir(), ".pi", "agent");
const DATA_FILE = join(AGENT_DIR, "usage.jsonl");
const DASHBOARD_FILE = join(AGENT_DIR, "usage-dashboard.html");
const MODELS_STORE_FILE = join(AGENT_DIR, "models-store.json");

type ModelPriceTier = {
  inputTokensAbove: number;
  input: number;
  output: number;
  cacheRead: number;
  cacheWrite: number;
};

type ModelPrice = {
  input: number;
  output: number;
  cacheRead: number;
  cacheWrite: number;
  tiers?: ModelPriceTier[];
};

// Fallback USD per 1M tokens when models-store.json is absent or lacks an entry.
const FALLBACK_PRICES: Record<string, ModelPrice> = {
  "gemini-4-neon": { input: 3, output: 15, cacheRead: 0.15, cacheWrite: 0.083333 },
  "gemini-4-carbon": { input: 2, output: 10, cacheRead: 0.1, cacheWrite: 0.1875 },
  "gemini-4-argon": { input: 2, output: 10, cacheRead: 0.1, cacheWrite: 0.1875 },
  "gemini-4-hydrogen": { input: 1.5, output: 7.5, cacheRead: 0.075, cacheWrite: 0.083333 },
  "gemini-3.8-flash": { input: 0.75, output: 3.75, cacheRead: 0.075, cacheWrite: 0.041667 },
  "gemini-3.7-flash": { input: 0.75, output: 3.75, cacheRead: 0.075, cacheWrite: 0.041667 },
  "gemini-3.6-flash": { input: 0.75, output: 3.75, cacheRead: 0.075, cacheWrite: 0.041667 },
  "gemini-3.5-flash": { input: 1.5, output: 9, cacheRead: 0.15, cacheWrite: 0.083333 },
  "gemini-3.5-flash-lite": { input: 0.3, output: 2.5, cacheRead: 0.03, cacheWrite: 0.083333 },
};

const MODEL_ALIASES: Record<string, string> = {
  "gemini-pro-orchestrator-neon": "gemini-4-neon",
  "gemini-pro-orchestrator-argon": "gemini-4-argon",
  "gemini-pro-orchestrator": "gemini-4-carbon",
};

const FREE_PROVIDERS = new Set(["lmstudio", "ollama"]);
const FREE_MODEL_RE = /(?:^|\/|:|-)free$|^stealth\//i;

function normalizeModelKey(model: string): string {
  return model.trim().toLowerCase().replace(/^~/, "").replace(/^[^/]+\//, "").replace(/\./g, "-");
}

function buildPriceIndex(entries: Array<[string, ModelPrice]>): Map<string, ModelPrice> {
  const index = new Map<string, ModelPrice>();
  for (const [id, price] of entries) {
    index.set(normalizeModelKey(id), price);
  }
  return index;
}

async function loadModelPrices(): Promise<Map<string, ModelPrice>> {
  const index = buildPriceIndex(Object.entries(FALLBACK_PRICES));
  if (!existsSync(MODELS_STORE_FILE)) return index;
  try {
    const store = JSON.parse(await readFile(MODELS_STORE_FILE, "utf8")) as Record<
      string,
      { models?: Array<{ id?: string; type?: string; cost?: Partial<ModelPrice> }> }
    >;
    // Prefer direct provider prices over aggregators when bare model IDs collide.
    const providerOrder = Object.keys(store).sort((a, b) => (a === "openrouter" ? -1 : b === "openrouter" ? 1 : 0));
    for (const providerName of providerOrder) {
      const provider = store[providerName];
      if (!Array.isArray(provider?.models)) continue;
      for (const model of provider.models) {
        const id = model?.id;
        const cost = model?.cost;
        if (!id || !cost || id.includes(":")) continue;
        if (model.type && model.type !== "chat") continue;
        if (typeof cost.input !== "number" || typeof cost.output !== "number") continue;
        const price: ModelPrice = {
          input: cost.input,
          output: cost.output,
          cacheRead: typeof cost.cacheRead === "number" ? cost.cacheRead : 0,
          cacheWrite: typeof cost.cacheWrite === "number" ? cost.cacheWrite : 0,
          ...(Array.isArray(cost.tiers) ? { tiers: cost.tiers } : {}),
        };
        index.set(`${providerName.toLowerCase()}/${id.toLowerCase()}`, price);
        index.set(normalizeModelKey(id), price);
      }
    }
  } catch {
    // Fall back to static rates if models-store.json cannot be read.
  }
  return index;
}

function estimateMissingCost(
  record: Pick<UsageRecord, "provider" | "model" | "input" | "output" | "cacheRead" | "cacheWrite" | "total" | "cost">,
  prices: Map<string, ModelPrice>,
): number {
  if (record.cost > 0 || record.total <= 0) return record.cost;
  if (FREE_PROVIDERS.has(record.provider.toLowerCase()) || FREE_MODEL_RE.test(record.model)) return record.cost;
  const exactKey = `${record.provider.toLowerCase()}/${record.model.toLowerCase()}`;
  const bareKey = normalizeModelKey(record.model);
  const aliasKey = MODEL_ALIASES[bareKey] ? normalizeModelKey(MODEL_ALIASES[bareKey]) : "";
  const price = prices.get(exactKey) ?? prices.get(bareKey) ?? (aliasKey ? prices.get(aliasKey) : undefined);
  if (!price) return record.cost;

  let rates: Omit<ModelPrice, "tiers"> = price;
  if (price.tiers?.length) {
    const promptTokens = record.input + record.cacheRead;
    for (const tier of [...price.tiers].sort((a, b) => a.inputTokensAbove - b.inputTokensAbove)) {
      if (promptTokens > tier.inputTokensAbove) rates = tier;
    }
  }
  return (
    record.input * rates.input +
    record.output * rates.output +
    record.cacheRead * rates.cacheRead +
    record.cacheWrite * rates.cacheWrite
  ) / 1_000_000;
}

type UsageRecord = {
  key: string;
  timestamp: string;
  project: string;
  provider: string;
  model: string;
  input: number;
  output: number;
  cacheRead: number;
  cacheWrite: number;
  total: number;
  cost: number;
};

type AssistantMessage = {
  role: "assistant";
  provider?: string;
  model?: string;
  usage?: {
    input?: number;
    output?: number;
    cacheRead?: number;
    cacheWrite?: number;
    total?: number;
    totalTokens?: number;
    cost?: { total?: number };
  };
  timestamp?: number;
};

function recordFrom(
  message: AssistantMessage,
  project: string,
  prices: Map<string, ModelPrice>,
  sessionFile = "live",
): UsageRecord | undefined {
  const usage = message.usage;
  if (!usage) return;
  const timestamp = new Date(message.timestamp ?? Date.now()).toISOString();
  const record: UsageRecord = {
    key: `${sessionFile}:${timestamp}:${message.provider ?? "unknown"}:${message.model ?? "unknown"}:${usage.totalTokens ?? usage.total ?? 0}`,
    timestamp,
    project,
    provider: message.provider ?? "unknown",
    model: message.model ?? "unknown",
    input: usage.input ?? 0,
    output: usage.output ?? 0,
    cacheRead: usage.cacheRead ?? 0,
    cacheWrite: usage.cacheWrite ?? 0,
    total: usage.totalTokens ?? usage.total ?? 0,
    cost: usage.cost?.total ?? 0,
  };
  record.cost = estimateMissingCost(record, prices);
  return record;
}

async function appendRecord(record: UsageRecord) {
  await mkdir(AGENT_DIR, { recursive: true });
  await appendFile(DATA_FILE, `${JSON.stringify(record)}\n`);
}

async function readRecords(prices?: Map<string, ModelPrice>): Promise<UsageRecord[]> {
  if (!existsSync(DATA_FILE)) return [];
  const priceMap = prices ?? (await loadModelPrices());
  const lines = (await readFile(DATA_FILE, "utf8")).split("\n");
  const records = new Map<string, UsageRecord>();
  for (const line of lines) {
    try {
      const record = JSON.parse(line) as UsageRecord;
      if (record.key) {
        record.cost = estimateMissingCost(record, priceMap);
        records.set(record.key, record);
      }
    } catch {
      // Ignore a partial/corrupt line; the next append remains usable.
    }
  }
  return [...records.values()];
}

async function syncSessions(prices?: Map<string, ModelPrice>) {
  const sessionsDir = join(AGENT_DIR, "sessions");
  if (!existsSync(sessionsDir)) return;
  const priceMap = prices ?? (await loadModelPrices());
  const known = new Set((await readRecords(priceMap)).map((record) => record.key));
  const projects = await readdir(sessionsDir, { withFileTypes: true });
  for (const projectDir of projects) {
    if (!projectDir.isDirectory()) continue;
    const dir = join(sessionsDir, projectDir.name);
    for (const file of await readdir(dir)) {
      if (!file.endsWith(".jsonl")) continue;
      const path = join(dir, file);
      try {
        const lines = (await readFile(path, "utf8")).split("\n");
        const header = JSON.parse(lines[0]) as { cwd?: string };
        for (const line of lines.slice(1)) {
          try {
            const entry = JSON.parse(line) as { type?: string; timestamp?: string; message?: AssistantMessage };
            if (entry.type !== "message" || entry.message?.role !== "assistant") continue;
            const record = recordFrom(entry.message, header.cwd ?? projectDir.name, priceMap, path);
            if (record && !known.has(record.key)) {
              await appendRecord(record);
              known.add(record.key);
            }
          } catch {
            // Ignore malformed historical entries.
          }
        }
      } catch {
        // A session can disappear while /usage-dashboard is scanning.
      }
    }
  }
}

function page(records: UsageRecord[]) {
  const json = JSON.stringify(records).replace(/</g, "\\u003c");
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Pi Usage</title><style>
:root{color-scheme:dark;--bg:#0b1020;--panel:#121a2d;--line:#263452;--text:#edf2ff;--muted:#91a0c0;--a:#72a7ff;--b:#8ce0c2}*{box-sizing:border-box}body{margin:0;background:radial-gradient(circle at 80% 0,#1b2d55 0,transparent 35%),var(--bg);color:var(--text);font:15px system-ui,-apple-system,sans-serif}main{max-width:1180px;margin:auto;padding:42px 24px 60px}h1{font-size:34px;margin:0 0 6px;letter-spacing:-1px}h2{font-size:17px;margin:0 0 18px}.sub,.muted{color:var(--muted)}.top{display:flex;justify-content:space-between;align-items:end;gap:20px;margin-bottom:28px}.tabs{display:flex;gap:8px;flex-wrap:wrap}.tabs button{border:1px solid var(--line);background:var(--panel);color:var(--muted);padding:9px 14px;border-radius:9px;cursor:pointer}.tabs button.on{background:var(--a);color:#071126;border-color:var(--a);font-weight:700}.grid{display:grid;grid-template-columns:repeat(4,1fr);gap:14px;margin-bottom:18px}.card,.panel{background:linear-gradient(145deg,#151f36,#10172a);border:1px solid var(--line);border-radius:14px;padding:19px;box-shadow:0 10px 30px #0002}.label{color:var(--muted);font-size:12px;text-transform:uppercase;letter-spacing:.08em}.big{font-size:27px;font-weight:750;margin-top:8px}.delta{color:var(--b);font-size:12px;margin-top:4px}.cols{display:grid;grid-template-columns:1.25fr 1fr;gap:18px;margin-top:18px}.bar{display:flex;align-items:center;gap:10px;margin:12px 0}.bar span:first-child{width:145px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#c9d4ef}.track{height:9px;background:#202c48;border-radius:99px;flex:1}.fill{height:100%;border-radius:99px;background:linear-gradient(90deg,var(--a),#a58cff)}.num{width:90px;text-align:right;color:var(--muted);font-variant-numeric:tabular-nums}.heat{display:grid;grid-template-columns:repeat(7,20px);gap:4px;margin-top:15px;width:max-content}.wd{width:20px;color:var(--muted);font-size:9px;line-height:18px;text-align:center}.cell{width:18px;height:18px;border-radius:4px;background:#1b2741;position:relative}.cell[data-n="1"]{background:#315487}.cell[data-n="2"]{background:#4178ae}.cell[data-n="3"]{background:#5eabe0}.cell[data-n="4"]{background:#8ce0c2}.cell:hover:after{content:attr(title);position:absolute;bottom:125%;left:50%;transform:translateX(-50%);background:#050914;color:white;padding:5px 7px;border-radius:5px;font-size:11px;white-space:nowrap;z-index:2}.chart{display:flex;align-items:flex-end;gap:3px;height:150px;margin-top:15px}.col{flex:1;min-width:5px;display:flex;flex-direction:column-reverse;border-radius:3px 3px 0 0;overflow:hidden;background:#141d33;position:relative}.col:hover{outline:1px solid var(--a)}.seg{width:100%}.legend{display:flex;flex-wrap:wrap;gap:12px;margin-top:12px;font-size:12px;color:#c9d4ef}.tip{position:fixed;display:none;background:#050914;color:#dfe7fb;border:1px solid var(--line);border-radius:8px;padding:10px 12px;font-size:12px;line-height:1.7;z-index:10;pointer-events:none;max-width:360px;box-shadow:0 8px 24px #000a;white-space:nowrap}.tip b{color:#fff}.tip .rows{display:flex;flex-direction:column;margin-top:4px}.tip .row{display:flex;justify-content:space-between;gap:18px}.sw{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:5px;vertical-align:-1px}.axis{display:flex;justify-content:space-between;color:var(--muted);font-size:11px;margin-top:7px}.days{display:flex;justify-content:space-between;color:var(--muted);font-size:11px;margin-top:7px}.empty{padding:35px;text-align:center;color:var(--muted)}@media(max-width:800px){.grid{grid-template-columns:repeat(2,1fr)}.cols{grid-template-columns:1fr}.top{display:block}.tabs{margin-top:18px}}@media(max-width:800px){.heat{grid-template-columns:repeat(7,17px)}.wd{width:17px}.cell{width:17px;height:17px}}@media(max-width:430px){main{padding:25px 14px}.grid{gap:8px}.card{padding:13px}.big{font-size:21px}}
</style></head><body><main><div class="top"><div><h1>Pi usage</h1><div class="sub">A quiet ledger of your tokens, models, and projects.</div></div><div class="tabs" id="tabs"><button type="button" data-days="7">7 days</button><button type="button" data-days="30">1 month</button><button type="button" data-days="90">3 months</button><button type="button" data-days="0">Overall</button></div></div><div class="muted" id="period" style="font-size:12px;margin:-14px 0 14px"></div><section class="grid" id="cards"></section><div class="cols"><section class="panel"><h2>Tokens by project</h2><div id="projects"></div></section><section class="panel"><h2>Models & providers</h2><div id="models"></div></section></div><section class="panel" style="margin-top:18px"><h2>Tokens per day</h2><div class="muted">Stacked by model. Hover a bar for details.</div><div class="legend" id="legend"></div><div class="tip" id="tip"></div><div class="chart" id="chart"></div><div class="axis"><span id="axis-start"></span><span id="axis-end"></span></div></section><section class="panel" style="margin-top:18px"><h2>Activity streak</h2><div class="muted">Every square is a day. Weeks run left to right. Brighter means more tokens.</div><div class="heat" id="heat"></div><div class="days"><span id="heat-start"></span><span>today</span></div></section><p class="muted" style="font-size:12px;margin-top:18px">Updated ${new Date().toLocaleString()} · ${records.length} recorded model responses</p></main><script>
const DATA=${json};let days=0;const fmt=n=>new Intl.NumberFormat('en',{notation:n>999999?'compact':'standard',maximumFractionDigits:1}).format(n||0);const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function render(){const now=Date.now(),cutoff=days?now-days*864e5:0,rs=DATA.filter(r=>{const t=Date.parse(r.timestamp);return Number.isFinite(t)&&(!cutoff||t>=cutoff)});const sum=k=>rs.reduce((a,r)=>a+(r[k]||0),0), total=sum('total');document.querySelectorAll('#tabs button').forEach(b=>b.classList.toggle('on',+b.dataset.days===days));document.getElementById('period').textContent=(days?'Showing usage since '+new Date(cutoff).toLocaleDateString():'Showing all recorded usage')+' · '+rs.length+' of '+DATA.length+' responses';document.getElementById('cards').innerHTML=[['Total tokens',total,'All token categories'],['Input tokens',sum('input'),'Prompts and context'],['Output tokens',sum('output'),'Generated responses'],['Estimated cost','$'+sum('cost').toFixed(2),'Reported USD · '+Math.round(sum('cacheRead')/((sum('input')+sum('cacheRead'))||1)*100)+'% of input cached']].map(x=>'<div class="card"><div class="label">'+x[0]+'</div><div class="big">'+(typeof x[1]==='string'?x[1]:fmt(x[1]))+'</div><div class="delta">'+x[2]+'</div></div>').join('');
function list(id,key,label){const m={};rs.forEach(r=>{const k=key==='model'?((r.provider||'unknown')+' / '+(r.model||'unknown')):(r[key]||'unknown');const e=m[k]=m[k]||{t:0,c:0};e.t+=r.total;e.c+=r.cost||0});const vals=Object.entries(m).sort((a,b)=>b[1].t-a[1].t),max=vals[0]?.[1].t||1;document.getElementById(id).innerHTML=vals.length?vals.map(([k,v])=>'<div class="bar"><span title="'+esc(k)+'">'+esc(label?label(k):k)+'</span><div class="track"><div class="fill" style="width:'+v.t/max*100+'%"></div></div><div class="num" title="$'+v.c.toFixed(4)+'">'+fmt(v.t)+' · $'+(v.c>=10?v.c.toFixed(0):v.c.toFixed(2))+'</div></div>').join(''):'<div class="empty">No usage in this period.</div>'}list('projects','project',x=>x.split('/').pop()||x);list('models','model',x=>x);
const PAL=['#72a7ff','#8ce0c2','#a58cff','#ffb86c','#ff7eb6','#6ee7f9','#f4d35e','#9be564'];const byDay={};const dayCount={};const dayCost={};rs.forEach(r=>{const d=new Date(r.timestamp);d.setHours(0,0,0,0);const k=d.toISOString().slice(0,10);(byDay[k]=byDay[k]||{})[r.provider+' / '+r.model]=(byDay[k][r.provider+' / '+r.model]||0)+r.total;dayCount[k]=(dayCount[k]||0)+1;dayCost[k]=(dayCost[k]||0)+(r.cost||0)});
let first=Object.keys(byDay).sort()[0];let start=new Date(first?first.slice(0,10):Date.now());start.setHours(0,0,0,0);if(days){const min=new Date(Date.now()-days*864e5);min.setHours(0,0,0,0);if(start<min)start=min}
const modelTotals={};for(const k in byDay)for(const m in byDay[k])modelTotals[m]=(modelTotals[m]||0)+byDay[k][m];const top=Object.entries(modelTotals).sort((a,b)=>b[1]-a[1]);const colorOf={};top.forEach(([m],i)=>colorOf[m]=PAL[i%PAL.length]);document.getElementById('legend').innerHTML=top.length?top.map(([m,v])=>'<span><i class="sw" style="background:'+colorOf[m]+'"></i>'+esc(m)+' · '+fmt(v)+'</span>').join(''):'<span class="muted">No usage in this period.</span>';
const dayMax=Math.max(1,...Object.values(byDay).map(d=>Object.values(d).reduce((a,b)=>a+b,0)));
let chart='';for(let d=new Date(start);d<=new Date();d.setDate(d.getDate()+1)){const k=d.toISOString().slice(0,10),day=byDay[k]||{};const dayTotal=Object.values(day).reduce((a,b)=>a+b,0);const segs=top.filter(([m])=>day[m]).map(([m])=>'<div class="seg" style="height:'+(day[m]/dayMax*140)+'px;background:'+colorOf[m]+'"></div>').join('');chart+='<div class="col" data-k="'+k+'" data-tip="'+k+'\\n'+fmt(dayTotal)+' tokens · '+(dayCount[k]||0)+' responses'+(segs?'\\n'+top.filter(([m])=>day[m]).map(([m])=>'· '+esc(m)+': '+fmt(day[m])).join('\\n'):'')+'">'+segs+'</div>'}document.getElementById('chart').innerHTML=chart;document.getElementById('axis-start').textContent=start.toLocaleDateString();document.getElementById('axis-end').textContent='today';
const tip=document.getElementById('tip');
document.getElementById('chart').onmouseover=e=>{const col=e.target.closest('.col');if(!col)return;const k=col.dataset.k,day=byDay[k]||{};const rows=top.filter(([m])=>day[m]).map(([m])=>'<div class="row"><span><i class="sw" style="background:'+colorOf[m]+'"></i>'+esc(m)+'</span><span>'+fmt(day[m])+'</span></div>').join('');tip.innerHTML='<b>'+new Date(k).toLocaleDateString(undefined,{weekday:'long',year:'numeric',month:'long',day:'numeric'})+'</b><br>'+fmt(Object.values(day).reduce((a,b)=>a+b,0))+' tokens · '+(dayCount[k]||0)+' responses · $'+((dayCost[k]||0)>=10?(dayCost[k]||0).toFixed(0):(dayCost[k]||0).toFixed(2))+(rows?'<div class="rows">'+rows+'</div>':'');tip.style.display='block';const r=col.getBoundingClientRect();tip.style.left=Math.min(window.innerWidth-tip.offsetWidth-8,Math.max(8,r.left+r.width/2-tip.offsetWidth/2))+'px';tip.style.bottom=(window.innerHeight-r.top+10)+'px'};
document.getElementById('chart').onmouseleave=()=>{tip.style.display='none'};const today=new Date();today.setHours(0,0,0,0);const counts={};rs.forEach(r=>{const d=new Date(r.timestamp);d.setHours(0,0,0,0);const k=d.toISOString().slice(0,10);counts[k]=(counts[k]||0)+r.total});const heatStart=new Date(today);heatStart.setDate(today.getDate()-89);heatStart.setDate(heatStart.getDate()-((heatStart.getDay()+6)%7));let html='';for(const w of['Mo','Tu','We','Th','Fr','Sa','Su'])html+='<div class="wd">'+w+'</div>';for(let d=new Date(heatStart);d<=today;d.setDate(d.getDate()+1)){const k=d.toISOString().slice(0,10),n=counts[k]||0;html+='<div class="cell" data-n="'+(n?Math.min(4,Math.ceil(n/(total/4||1))):0)+'" title="'+k+': '+fmt(n)+' tokens"></div>'}document.getElementById('heat').innerHTML=html;document.getElementById('heat-start').textContent=heatStart.toLocaleDateString()}
document.querySelectorAll('#tabs button').forEach(b=>b.onclick=()=>{days=+b.dataset.days;render()});render();</script></body></html>`;
}

export default function (pi: ExtensionAPI) {
  let cachedPrices: Promise<Map<string, ModelPrice>> | undefined;
  const getPrices = () => (cachedPrices ??= loadModelPrices());

  pi.on("message_end", async (event, ctx) => {
    if (event.message.role !== "assistant") return;
    const record = recordFrom(event.message, ctx.cwd, await getPrices(), ctx.sessionManager.getSessionFile() ?? "live");
    if (record) await appendRecord(record).catch(() => undefined);
  });

  pi.registerCommand("usage-dashboard", {
    description: "Open the interactive Pi token usage dashboard",
    handler: async (_args, ctx) => {
      cachedPrices = loadModelPrices();
      const prices = await cachedPrices;
      await syncSessions(prices);
      const records = await readRecords(prices);
      await writeFile(DASHBOARD_FILE, page(records), "utf8");
      const result = await pi.exec("xdg-open", [DASHBOARD_FILE]);
      if (result.code !== 0) ctx.ui.notify(`Dashboard saved to ${DASHBOARD_FILE}`, "warning");
      else ctx.ui.notify("Usage dashboard opened", "info");
    },
  });
}
