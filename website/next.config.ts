import type { NextConfig } from 'next';

const config: NextConfig = {
  transpilePackages: ['three'],
  // The Flutter project one folder up has its own files; keep Next inside this one.
  turbopack: { root: __dirname },
};

export default config;
