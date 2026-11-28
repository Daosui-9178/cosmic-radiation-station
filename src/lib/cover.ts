// 列表卡片封面图的解析逻辑
// 优先级：frontmatter 的 cover > 正文第一张图 > 默认图

export const DEFAULT_COVER = '/images/default-cover.png';

const MARKDOWN_IMAGE = /!\[[^\]]*\]\(\s*([^)\s]+)(?:\s+"[^"]*")?\s*\)/;
const HTML_IMAGE = /<img[^>]+src=["']([^"']+)["']/i;

type CoverSource = {
  data: { cover?: string };
  body?: string;
};

/** 从 Markdown 正文里找出第一张图片的地址 */
export function findFirstImage(body?: string): string | null {
  if (!body) return null;

  const markdownMatch = body.match(MARKDOWN_IMAGE);
  if (markdownMatch?.[1]) return markdownMatch[1];

  const htmlMatch = body.match(HTML_IMAGE);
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
