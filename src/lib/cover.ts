// 列表卡片封面图的解析逻辑
// 优先级：frontmatter 的 cover > 正文第一张图 > 默认图

export const DEFAULT_COVER = '/images/default-cover.png';

const MARKDOWN_IMAGE = /!\[[^\]]*\]\(\s*([^)\s]+)(?:\s+"[^"]*")?\s*\)/;
const HTML_IMAGE = /<img[^>]+src=["']([^"']+)["']/i;

// 围栏代码块（``` 或 ~~~，长度 ≥3，首尾需配对）与行内代码
const FENCED_CODE = /^[ \t]*(`{3,}|~{3,})[^\n]*\n[\s\S]*?^[ \t]*\1[ \t]*$/gm;
const INLINE_CODE = /`[^`\n]*`/g;

/**
 * 去掉代码块和行内代码。
 * 否则文章里「演示」图片语法的示例代码会被误当成真正的封面图。
 */
function stripCode(body: string): string {
  return body.replace(FENCED_CODE, '').replace(INLINE_CODE, '');
}

type CoverSource = {
  data: { cover?: string };
  body?: string;
};

/** 从 Markdown 正文里找出第一张图片的地址（忽略代码块里的示例） */
export function findFirstImage(body?: string): string | null {
  if (!body) return null;

  const text = stripCode(body);

  const markdownMatch = text.match(MARKDOWN_IMAGE);
  if (markdownMatch?.[1]) return markdownMatch[1];

  const htmlMatch = text.match(HTML_IMAGE);
  if (htmlMatch?.[1]) return htmlMatch[1];

  return null;
}

/**
 * 决定卡片使用哪张图。
 * 只有「以 / 开头的站内绝对路径」或「http(s) 外链」能直接用；
 * 相对路径（./xxx.png）在列表页无法引用，会回退到默认图。
 */
export function resolveCover(entry: CoverSource): string {
  if (entry.data.cover) return entry.data.cover;

  const first = findFirstImage(entry.body);
  if (first && (first.startsWith('/') || /^https?:\/\//i.test(first))) {
    return first;
  }

  return DEFAULT_COVER;
}
