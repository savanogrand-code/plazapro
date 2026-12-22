// Campus wording for study materials. No imports, so it can be tested outside Deno.

export type Campus = { id: string; name: string; short_name: string | null };

export const shortName = (c: Campus) => (c.short_name || c.name).trim();

/** The built-in PDF fonts only hold Western letters: "Ọlá" becomes "Ola", anything else unknown is dropped. */
export const pdfText = (s: string) =>
  s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[‘’]/g, "'").replace(/[“”]/g, '"').replace(/[–—]/g, "-")
    .replace(/[^\x20-\x7e•]/g, "").replace(/ {3,}/g, "  ").trim();

export const watermarkText = (c: Campus) =>
  pdfText(`PLAZA VERIFIED • ${shortName(c).toUpperCase()} ACADEMIC ARCHIVE • DO NOT RE-UPLOAD`);

export const bannerText = (c: Campus) => pdfText(`${c.name.toUpperCase()}  •  PLAZA ACADEMIC ARCHIVE`);

/** The largest size up to [max] at which the text fits [width]. */
export const fitSize = (widthAt: (size: number) => number, max: number, width: number) =>
  Math.min(max, (max * width) / Math.max(widthAt(max), 1));
