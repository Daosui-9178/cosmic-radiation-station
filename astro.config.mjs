// @ts-check
import { defineConfig } from 'astro/config';

// 给 Markdown 正文里的图片加 loading="lazy" + decoding="async"：
// 页面先渲染出来，图片滚到视口附近才加载；慢网下大量图片也不会卡住渲染和页面切换。
function rehypeLazyImages() {
  return (tree) => {
    const walk = (node) => {
      if (node.type === 'element' && node.tagName === 'img') {
        node.properties = node.properties || {};
        node.properties.loading = 'lazy';
        node.properties.decoding = 'async';
      }
      (node.children || []).forEach(walk);
    };
    walk(tree);
  };
}

// 站点配置。
// 正式上线后，把 site 改成你的真实网址（例如 GitHub Pages 的地址），
// 有助于生成正确的链接和站点地图。
export default defineConfig({
  markdown: {
    rehypePlugins: [rehypeLazyImages],
  },
  // site: 'https://你的用户名.github.io',
});
