.pragma library

// Words of a lyric line with start and duration. Word-timed lyrics give them
// exactly; for line-timed ones the line's time is shared out by word length.
function wordsFor(lines, lineIndex) {
    if (lineIndex < 0 || lineIndex >= lines.length)
        return [];
    const line = lines[lineIndex];
    const next = lineIndex + 1 < lines.length ? lines[lineIndex + 1].time : line.time + 4;

    if (line.words && line.words.length > 0) {
        const out = [];
        let current = null;
        for (let i = 0; i < line.words.length; i++) {
            const part = line.words[i];
            if (!current)
                current = { t: part.t, end: part.t + (part.d ?? 0), text: "" };
            current.text += part.text ?? "";
            current.end = Math.max(current.end, part.t + (part.d ?? 0));
            if (part.sp || i === line.words.length - 1) {
                out.push({ t: current.t, d: Math.max(0.05, current.end - current.t), text: current.text });
                current = null;
            }
        }
        return out;
    }

    const parts = (line.text ?? "").split(/\s+/).filter(part => part.length > 0);
    if (parts.length === 0)
        return [];
    // Leave the tail of the gap as breathing room before the next line.
    const span = Math.max(0.6, Math.min(next - line.time, 8)) * 0.8;
    let total = 0;
    for (const part of parts)
        total += part.length + 1;
    const out = [];
    let at = line.time;
    for (const part of parts) {
        const share = span * (part.length + 1) / total;
        out.push({ t: at, d: share, text: part });
        at += share;
    }
    return out;
}
