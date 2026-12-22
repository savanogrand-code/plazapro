// Works out what a paper is, from its file name and the AI. No imports, so it can be tested outside Deno.
// Anything we don't know stays empty: a guess would end up printed on the paper.

export type Details = {
  courseCode: string;
  courseTitle: string;
  faculty: string;
  department: string;
  level: string;
  sessionYear: string;
  semester: string;
  materialType: string;
};

const TYPES = ["pastQuestion", "handout", "summary", "textbook"];
const NOT_COURSES = ["IMG", "DSC", "PXL", "WA", "VID", "PIC", "SCAN", "DOC", "PAGE", "PG", "FILE", "COPY", "PART"];

/** "2022/2023", "2022-2023", "2022_2023", "2022 2023" and "2022-23" become "2022/2023"; other years give "". */
export function readSession(text: string): string {
  for (const m of text.matchAll(/(?<!\d)(20\d{2})\s*[\/_\-– ]\s*((?:20)?\d{2})(?!\d)/g)) {
    if (Number(m[2].slice(-2)) === (Number(m[1]) + 1) % 100) return `${m[1]}/${Number(m[1]) + 1}`;
  }
  return "";
}

export function readCourseCode(text: string): string {
  for (const m of text.replace(/[_\-]/g, " ").matchAll(/\b([A-Za-z]{2,4})\s*(\d{3})\b/g)) {
    if (!NOT_COURSES.includes(m[1].toUpperCase())) return `${m[1].toUpperCase()} ${m[2]}`;
  }
  return "";
}

export const levelOf = (code: string) => (/ [1-5]\d\d$/.test(code) ? `${code.split(" ")[1][0]}00 Level` : "");

/** The faculty and department of common course prefixes. */
export function facultyOf(code: string): [string, string] {
  const p = code.split(" ")[0];
  const known: [string, Record<string, string>][] = [
    ["General Studies & Humanities", { GST: "General Studies Division", GNS: "General Studies Division" }],
    ["Science", {
      CSC: "Computer Science", CMP: "Computer Science", MTH: "Mathematics", PHY: "Physics", CHM: "Chemistry",
      STA: "Statistics", BIO: "Biological Sciences", ZOO: "Biological Sciences", BOT: "Biological Sciences",
    }],
    ["Social Sciences", { ECO: "Economics", POL: "Political Science", SOC: "Sociology", PSY: "Psychology", GEO: "Geography", MC: "Mass Communication" }],
    ["Basic Medical Sciences", { BCH: "Biochemistry", ANA: "Anatomy", PHS: "Physiology", NUR: "Nursing Science" }],
    ["Agriculture", { AGR: "Agriculture", AEC: "Agricultural Economics & Extension" }],
    ["Management Sciences", { ACC: "Accounting", BUS: "Business Administration", BA: "Business Administration", PAD: "Public Administration" }],
    ["Arts & Humanities", { ENG: "English & Literary Studies", HIS: "History & International Studies", FRN: "French" }],
  ];
  for (const [faculty, departments] of known) if (departments[p]) return [faculty, departments[p]];
  return ["", ""];
}

export function fromFileName(name: string): Details {
  const base = name.replace(/\.[a-zA-Z0-9]+$/, "");
  const text = base.replace(/[_\-]/g, " ");
  const courseCode = readCourseCode(base);
  const [faculty, department] = facultyOf(courseCode);
  const title = text
    .replace(/\b[A-Za-z]{2,4}\s*\d{3,}\b/g, "")
    .replace(/\b20\d{2}(\s*[\/ ]\s*(20)?\d{2})?\b/g, "")
    .replace(/\b(past\s*questions?|pq|handout|exam|test|(first|second|1st|2nd)\s*semester)\b/gi, "")
    .replace(/\s+/g, " ")
    .trim();
  return {
    courseCode,
    courseTitle: /[A-Za-z]{3}/.test(title) ? title : "",
    faculty,
    department,
    level: levelOf(courseCode),
    sessionYear: readSession(base),
    semester: /second\s*sem|2nd\s*sem/i.test(text) ? "Second Semester" : /first\s*sem|1st\s*sem/i.test(text) ? "First Semester" : "",
    materialType: /handout|lecture\s*note|slides|module/i.test(text) ? "handout"
      : /summary|revision|exam\s*prep/i.test(text) ? "summary"
      : /textbook|reference\s*book/i.test(text) ? "textbook"
      : "pastQuestion",
  };
}

/** What the AI read from the page wins over the file name, once it looks right. */
// deno-lint-ignore no-explicit-any
export function withAi(d: Details, ai: any): Details {
  const s = (v: unknown, max = 120) => (typeof v === "string" && !/^(unknown|n\/?a|null|none)$/i.test(v.trim()) ? v.trim().slice(0, max) : "");
  const courseCode = readCourseCode(s(ai?.course_code)) || d.courseCode;
  const [faculty, department] = facultyOf(courseCode);
  const level = s(ai?.level), semester = s(ai?.semester), type = s(ai?.material_type);
  return {
    courseCode,
    courseTitle: s(ai?.course_title) || d.courseTitle,
    faculty: s(ai?.faculty) || faculty,
    department: s(ai?.department) || department,
    level: /^[1-5]00 Level$/.test(level) ? level : levelOf(courseCode),
    sessionYear: readSession(s(ai?.session_year)) || d.sessionYear,
    semester: /^(First|Second) Semester$/.test(semester) ? semester : d.semester,
    materialType: TYPES.includes(type) ? type : d.materialType,
  };
}

/** The kind of file, from its first bytes; names and types sent by phones are often wrong. */
export function fileKind(b: Uint8Array): "pdf" | "png" | "jpg" | null {
  const head = String.fromCharCode(...b.slice(0, 1024));
  if (head.includes("%PDF-")) return "pdf";
  if (head.startsWith("\x89PNG")) return "png";
  if (b[0] === 0xff && b[1] === 0xd8) return "jpg";
  return null;
}
