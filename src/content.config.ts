import { defineCollection, z } from 'astro:content';
import { glob } from 'astro/loaders';

// 两种内容共用的字段结构
const baseSchema = z.object({
  title: z.string(), // 标题（必填）
  description: z.string().optional(), // 简介（可选，显示在列表里）
  date: z.coerce.date(), // 日期（必填，用于排序）
  tags: z.array(z.string()).default([]), // 标签（可选）
});

// 日记集合：src/content/posts/ 里的每个 .md 文件都是一篇日记
const posts = defineCollection({
  loader: glob({ pattern: '**/*.md', base: './src/content/posts' }),
  schema: baseSchema,
});

// 文章集合：src/content/articles/ 里的每个 .md 文件都是一篇文章
const articles = defineCollection({
  loader: glob({ pattern: '**/*.md', base: './src/content/articles' }),
  schema: baseSchema,
});

export const collections = { posts, articles };
