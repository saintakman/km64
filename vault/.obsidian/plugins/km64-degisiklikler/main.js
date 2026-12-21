"use strict";

const { Plugin, PluginSettingTab, Setting, Notice } = require("obsidian");
const { execFile } = require("child_process");
const { createHash } = require("crypto");
const fs = require("fs");
const os = require("os");
const path = require("path");

const DEFAULTS = {
  repoUrl: "https://github.com/saintakman/km64",
  gitPath: "git",
  minutes: 5,
};

const FOLDER = "Değişiklikler";
const NOTES_DIR = "vault/";
const MAIN_NOTE = "Son Değişiklikler";
const MARKER = "<!-- km64-degisiklikler: otomatik üretilir, elle düzenleme -->";
const MAX_COMMITS = 200;
const MAX_FILES = 12;
const MAX_MESSAGES = 10;

const AREAS = [
  ["scripts/", "Kod"],
  ["scenes/", "Sahneler"],
  ["data/", "Oyun verisi"],
  ["docs/", "Tasarım belgeleri"],
  ["assets/", "Görsel ve ses"],
  ["tests/", "Testler"],
  ["vault/", "Vault notları"],
];

const areaOf = (file) => (AREAS.find(([p]) => file.startsWith(p)) || [null, "Proje ayarları"])[1];
const unique = (list) => [...new Set(list)];

// Commit mesajları ve adlar düz metin olarak görünsün diye Markdown işaretlerini etkisizleştirir.
const esc = (s) => s.replace(/[\\`*_\[\]<>|#~$%=^]/g, "\\$&");
const code = (s) => "`" + s.replace(/`/g, "'") + "`";
const noteName = (s) => s.replace(/[\\/:*?"<>|#^\[\]\x00-\x1f]/g, "-").replace(/^[. ]+|[. ]+$/g, "") || "Bilinmeyen";

// CLAUDE.md'deki kayıt satırları. Alan, bir sonraki alana ya da boş satıra kadar sürer.
const FIELDS = ["Kim", "Ne", "Neden", "Durum", "Diğer Claude'a"];
function fieldsOf(body) {
  const found = [];
  let current = null;
  for (const line of body.replace(/’/g, "'").split("\n")) {
    const name = FIELDS.find((f) => line.startsWith(`${f}:`));
    if (name) found.push((current = { name, text: line.slice(name.length + 1).trim() }));
    else if (!line.trim()) current = null;
    else if (current) current.text += ` ${line.trim()}`;
  }
  return found.filter((f) => f.text);
}
const messageOf = (c) => fieldsOf(c.body).filter((f) => f.name === "Diğer Claude'a" && !/^yok\.?$/i.test(f.text)).map((f) => f.text).join(" ");
// Bulutta çalışan iki Claude da git'e "Claude" adıyla yazar, kişiyi Kim satırı ayırır.
const whoOf = (c) => (fieldsOf(c.body).find((f) => f.name === "Kim") || { text: c.author }).text;

const pad = (n) => String(n).padStart(2, "0");
const dayOf = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const timeOf = (d) => `${pad(d.getHours())}:${pad(d.getMinutes())}`;

function parseLog(out) {
  return out
    .split("\x1e")
    .slice(1)
    .map((record) => {
      const [head, files = ""] = record.split("\x1d");
      const [hash, author, date, subject, body] = head.split("\x1f");
      return { hash, author, date: new Date(date), subject, body: body.trim(), files: files.split("\0").map((f) => f.replace(/^\n+/, "")).filter(Boolean) };
    });
}

const isNote = (name) => !name.split("/").some((part) => part.startsWith(".")) && !name.startsWith(`${FOLDER}/`);
const isPointer = (data) => data.length < 1024 && data.toString("utf8").startsWith("version https://git-lfs.github.com/spec/");

// Dosyanın depoda alacağı blob kimlikleri: metin olarak, olduğu gibi ve Git LFS işaretçisi olarak.
function blobIds(data) {
  const id = (buf) => createHash("sha1").update(`blob ${buf.length}\0`).update(buf).digest("hex");
  const oid = createHash("sha256").update(data).digest("hex");
  return [
    id(Buffer.from(data.toString("latin1").replace(/\r\n/g, "\n"), "latin1")),
    id(data),
    id(Buffer.from(`version https://git-lfs.github.com/spec/v1\noid sha256:${oid}\nsize ${data.length}\n`)),
  ];
}

// Klon olmayan vault'ta notları main'e eşitler. Depoda hiç bulunmamış bir içeriğin üzerine yazmaz,
// yani bu bilgisayarda düzenlenen not kaybolmaz. Dokunulmayan notları döndürür.
async function syncNotes(repo, vault) {
  const kept = { edited: [], onlyHere: [], failed: [] };
  const adapter = vault.adapter;
  const wanted = await repo.notes();
  if (!wanted.size) return kept;

  const local = [];
  const walk = async (dir) => {
    const { files, folders } = await adapter.list(dir);
    local.push(...files.filter(isNote));
    for (const f of folders) if (isNote(`${f}/`)) await walk(f);
  };
  await walk("/");
  const names = new Map(local.map((f) => [f.normalize("NFC"), f]));

  for (const [name, id] of wanted) {
    const existing = names.get(name.normalize("NFC"));
    if (existing) {
      const ids = blobIds(Buffer.from(await adapter.readBinary(existing)));
      if (ids.includes(id)) continue;
      if (!(await Promise.all(ids.map((i) => repo.knows(i)))).includes(true)) {
        kept.edited.push(existing);
        continue;
      }
    }
    try {
      const data = await repo.blob(id);
      const dir = name.split("/").slice(0, -1).join("/");
      if (dir && !(await adapter.exists(dir))) await adapter.mkdir(dir);
      await adapter.writeBinary(existing || name, data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength));
    } catch (err) {
      console.error("km64-degisiklikler", name, err);
      kept.failed.push(name);
    }
  }

  const wantedNames = new Set([...wanted.keys()].map((n) => n.normalize("NFC")));
  for (const [nfc, file] of names) {
    if (wantedNames.has(nfc)) continue;
    const ids = blobIds(Buffer.from(await adapter.readBinary(file)));
    const old = (await repo.wasInMain(nfc)) && (await Promise.all(ids.map((i) => repo.knows(i)))).includes(true);
    if (old) await adapter.trashLocal(file);
    else kept.onlyHere.push(file);
  }
  return kept;
}

class Repo {
  constructor(settings) {
    this.url = settings.repoUrl.trim().replace(/\/+$/, "").replace(/\.git$/, "");
    this.git = settings.gitPath.trim() || "git";
    // Çalışma kopyasından ayrı bir kopya: kimsenin dalına ya da kaydedilmemiş işine dokunmaz.
    this.dir = path.join(os.homedir(), ".km64-degisiklikler", noteName(this.url.replace(/^\w+:\/\//, "")) + ".git");
  }

  run(args, { encoding = "utf8", input } = {}) {
    return new Promise((resolve, reject) => {
      const child = execFile(
        this.git,
        ["-c", "core.quotepath=false", ...args],
        { encoding, maxBuffer: 256 * 1024 * 1024, windowsHide: true, env: { ...process.env, GIT_TERMINAL_PROMPT: "0" } },
        (err, stdout, stderr) => (err ? reject(new Error(err.code === "ENOENT" ? "Git bulunamadı" : String(stderr).trim() || err.message)) : resolve(stdout))
      );
      child.stdin.on("error", () => {});
      child.stdin.end(input);
    });
  }

  at(...args) {
    return this.run(["--git-dir", this.dir, ...args]);
  }

  async sync() {
    if (!fs.existsSync(path.join(this.dir, "HEAD"))) {
      fs.mkdirSync(path.dirname(this.dir), { recursive: true });
      await this.run(["clone", "--bare", "--", this.url, this.dir]);
    }
    await this.at("fetch", "--prune", "--quiet", "origin", "+refs/heads/*:refs/heads/*");
  }

  async log(...range) {
    return parseLog(
      await this.at("log", "--no-merges", `-n${MAX_COMMITS}`, "-z", "--name-only", "--format=%x1e%H%x1f%an%x1f%aI%x1f%s%x1f%b%x1d", ...range, "--")
    );
  }

  async main() {
    return (await this.at("symbolic-ref", "HEAD")).trim();
  }

  // main'deki notlar: vault içindeki yol -> git blob kimliği
  async notes() {
    const out = await this.at("ls-tree", "-r", "-z", await this.main(), "--", NOTES_DIR);
    const notes = new Map();
    for (const row of out.split("\0").filter(Boolean)) {
      const [info, file] = row.split("\t");
      const name = file.slice(NOTES_DIR.length);
      if (isNote(name)) notes.set(name, info.split(" ")[2]);
    }
    return notes;
  }

  async blob(id) {
    const data = await this.run(["--git-dir", this.dir, "cat-file", "blob", id], { encoding: "buffer" });
    if (!isPointer(data)) return data;
    return this.run(["--git-dir", this.dir, "lfs", "smudge"], { encoding: "buffer", input: data });
  }

  knows(id) {
    return this.at("cat-file", "-e", id).then(() => true, () => false);
  }

  async wasInMain(name) {
    return Boolean(await this.at("--literal-pathspecs", "log", "-n1", "--format=%H", await this.main(), "--", NOTES_DIR + name));
  }

  async read() {
    const main = await this.main();
    const merged = await this.log(main);
    const refs = (await this.at("for-each-ref", "--format=%(refname)", "refs/heads")).split("\n").filter(Boolean);
    const branches = [];
    for (const ref of refs) {
      if (ref === main) continue;
      const commits = await this.log(ref, `^${main}`);
      if (!commits.length) continue;
      const files = (await this.at("diff", "--name-only", "-z", `${main}...${ref}`, "--")).split("\0").filter(Boolean);
      // Squash merge sonrası silinmemiş dal: dosyaları main ile aynıysa iş bitmiştir.
      // Dosyasız dal, işe başlama duyurusudur ve gösterilir.
      if (files.length && !(await this.at("--literal-pathspecs", "diff", "--name-only", "-z", main, ref, "--", ...files))) continue;
      branches.push({ name: ref.slice("refs/heads/".length), commits, files });
    }
    branches.sort((a, b) => b.commits[0].date - a.commits[0].date);
    return { mainName: main.slice("refs/heads/".length), merged, branches };
  }
}

function render(url, { mainName, merged, branches }, kept) {
  const all = [
    ...branches.flatMap((b) => b.commits.map((c) => ({ ...c, branch: b.name }))),
    ...merged.map((c) => ({ ...c, branch: null })),
  ];
  const seen = new Set();
  const commits = all.filter((c) => !seen.has(c.hash) && seen.add(c.hash)).sort((a, b) => b.date - a.date);

  const link = (folder, name) => `[[${FOLDER}/${folder}/${noteName(name)}|${noteName(name)}]]`;
  const person = (name) => link("Kişiler", name);
  const area = (name) => link("Konular", name);
  const fileList = (files) =>
    files.slice(0, MAX_FILES).map(code).join(", ") + (files.length > MAX_FILES ? ` ve ${files.length - MAX_FILES} dosya daha` : "");

  const entry = (c) => {
    const areas = unique(c.files.map(areaOf));
    const where = c.branch ? `dal ${code(c.branch)}` : `${code(mainName)} içinde`;
    return [
      `- **${timeOf(c.date)}** ${person(whoOf(c))}: ${esc(c.subject)} ([fark](${url}/commit/${c.hash}))`,
      `    - ${where}${areas.length ? " · " + areas.map(area).join(", ") : ""}`,
      ...(c.files.length ? [`    - ${fileList(c.files)}`] : []),
      ...fieldsOf(c.body).map((f) => `    - **${f.name}:** ${esc(f.text)}`),
    ].join("\n");
  };
  const timeline = (list) => {
    if (!list.length) return "Kayıt yok.";
    const days = new Map();
    for (const c of list) days.set(dayOf(c.date), [...(days.get(dayOf(c.date)) || []), c]);
    return [...days].map(([day, cs]) => `### ${day}\n\n${cs.map(entry).join("\n")}`).join("\n\n");
  };
  const branchBlock = (b) => {
    const last = b.commits[0];
    return [
      `### ${esc(b.name)}`,
      "",
      `- Kim: ${unique(b.commits.map(whoOf)).map(person).join(", ")}`,
      ...(b.files.length ? [`- Konu: ${unique(b.files.map(areaOf)).map(area).join(", ")}`] : []),
      `- Son iş: ${esc(last.subject)} (${dayOf(last.date)} ${timeOf(last.date)})`,
      `- Dosyalar: ${b.files.length ? fileList(b.files) : "henüz yok, işe başlandı"}`,
    ].join("\n");
  };

  const touched = new Map();
  for (const b of branches) for (const f of b.files) touched.set(f, [...(touched.get(f) || []), b]);
  const overlaps = [...touched].filter(([, bs]) => bs.length > 1);

  const messages = commits.filter(messageOf).slice(0, MAX_MESSAGES);

  const page = (title, body) => `${MARKER}\n\n# ${title}\n\n${body}\n`;
  const keptBlock = (title, files) => (files.length ? [`> [!info] ${title}\n` + files.map((f) => `> - [[${f.replace(/\.md$/, "")}]]`).join("\n")] : []);
  const notes = {};
  notes[`${MAIN_NOTE}.md`] = page(
    MAIN_NOTE,
    [
      ...(overlaps.length
        ? [
            "> [!warning] Aynı dosya birden fazla dalda değişiyor\n" +
              overlaps
                .map(([f, bs]) => `> - ${code(f)}: ${bs.map((b) => `${code(b.name)} (${unique(b.commits.map(whoOf)).map(esc).join(", ")})`).join(" ve ")}`)
                .join("\n"),
          ]
        : []),
      ...keptBlock("Bu bilgisayarda değiştirilmiş notlar, depodaki hâliyle güncellenmedi", kept.edited),
      ...keptBlock("Yalnızca bu bilgisayarda olan dosyalar, depoda yok", kept.onlyHere),
      ...keptBlock("Depodan alınamayan dosyalar", kept.failed),
      "## Şu an üzerinde çalışılanlar",
      branches.length ? branches.map(branchBlock).join("\n\n") : "Birleştirilmemiş dal yok.",
      "## Claude'ların birbirine notları",
      messages.length
        ? messages.map((c) => `- **${dayOf(c.date)} ${timeOf(c.date)}** ${esc(whoOf(c))}: ${esc(messageOf(c))} ([commit](${url}/commit/${c.hash}))`).join("\n")
        : "Not yok.",
      "## Zaman çizelgesi",
      timeline(commits),
    ].join("\n\n")
  );
  for (const name of unique(commits.map((c) => noteName(whoOf(c))))) {
    const mine = branches.filter((b) => b.commits.some((c) => noteName(whoOf(c)) === name));
    notes[`Kişiler/${name}.md`] = page(
      name,
      [
        "## Açık dalları",
        mine.length ? mine.map(branchBlock).join("\n\n") : "Birleştirilmemiş dal yok.",
        "## Yaptıkları",
        timeline(commits.filter((c) => noteName(whoOf(c)) === name)),
      ].join("\n\n")
    );
  }
  for (const name of unique([...AREAS.map(([, a]) => a), "Proje ayarları"])) {
    notes[`Konular/${name}.md`] = page(name, timeline(commits.filter((c) => c.files.some((f) => areaOf(f) === name))));
  }
  return notes;
}

module.exports = class Km64Changes extends Plugin {
  async onload() {
    this.settings = { ...DEFAULTS, ...(await this.loadData()) };
    this.status = this.addStatusBarItem();
    this.addCommand({ id: "yenile", name: "Şimdi yenile", callback: () => this.refresh(true) });
    this.addCommand({ id: "ac", name: "Son değişiklikleri aç", callback: () => this.open() });
    this.addRibbonIcon("git-branch", "Son değişiklikleri aç", () => this.open());
    this.addSettingTab(new Km64SettingTab(this.app, this));
    this.app.workspace.onLayoutReady(() => {
      this.refresh(false);
      this.schedule();
    });
  }

  onunload() {
    window.clearInterval(this.timer);
  }

  schedule() {
    window.clearInterval(this.timer);
    this.timer = window.setInterval(() => this.refresh(false), Math.max(1, Number(this.settings.minutes) || DEFAULTS.minutes) * 60000);
  }

  async open() {
    await this.refresh(false);
    await this.app.workspace.openLinkText(`${FOLDER}/${MAIN_NOTE}`, "", false);
  }

  refresh(loud) {
    if (!this.running) this.running = this.update().finally(() => (this.running = null));
    return this.running.then(
      () => loud && new Notice("Km 64: değişiklikler güncellendi"),
      (err) => {
        console.error("km64-degisiklikler", err);
        this.status.setText("Km 64: güncellenemedi");
        if (loud) new Notice(`Km 64 güncellenemedi: ${err.message}`, 10000);
      }
    );
  }

  async update() {
    this.status.setText("Km 64: güncelleniyor");
    const repo = new Repo(this.settings);
    await repo.sync();
    const adapter = this.app.vault.adapter;
    // Vault deponun klonundaysa notları git yönetir, orada dosyalara dokunulmaz.
    const inClone = fs.existsSync(path.join(adapter.getBasePath(), "..", ".git"));
    const kept = inClone ? { edited: [], onlyHere: [], failed: [] } : await syncNotes(repo, this.app.vault);
    const notes = render(repo.url, await repo.read(), kept);
    for (const dir of [FOLDER, `${FOLDER}/Kişiler`, `${FOLDER}/Konular`]) {
      if (!(await adapter.exists(dir))) await adapter.mkdir(dir);
    }
    // Her bilgisayar kendi notlarını üretir. Depoya girerlerse gereksiz çakışma çıkarırlar.
    if (!(await adapter.exists(`${FOLDER}/.gitignore`))) await adapter.write(`${FOLDER}/.gitignore`, "*\n");
    for (const [name, text] of Object.entries(notes)) {
      const file = `${FOLDER}/${name}`;
      const old = (await adapter.exists(file)) ? await adapter.read(file) : null;
      if (old === text) continue;
      if (old !== null && !old.startsWith(MARKER)) throw new Error(`${file} elle yazılmış, üzerine yazılmadı`);
      await adapter.write(file, text);
    }
    this.status.setText(`Km 64: ${timeOf(new Date())} güncel`);
  }
};

class Km64SettingTab extends PluginSettingTab {
  constructor(app, plugin) {
    super(app, plugin);
    this.plugin = plugin;
  }

  display() {
    this.containerEl.empty();
    const field = (name, desc, key) =>
      new Setting(this.containerEl)
        .setName(name)
        .setDesc(desc)
        .addText((t) =>
          t.setValue(String(this.plugin.settings[key])).onChange(async (v) => {
            this.plugin.settings[key] = v;
            await this.plugin.saveData(this.plugin.settings);
            this.plugin.schedule();
          })
        );
    field("Depo adresi", "Değişiklikleri okunacak GitHub deposu.", "repoUrl");
    field("Yenileme aralığı (dakika)", "En az 1.", "minutes");
    field("Git yolu", "Git bulunamazsa git.exe dosyasının tam yolu.", "gitPath");
  }
}
