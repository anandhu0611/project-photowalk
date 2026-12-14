import type { NextConfig } from "next";
import { readAppEnv } from "./lib/env";

readAppEnv(process.env);

const nextConfig: NextConfig = {
  poweredByHeader: false,
};

export default nextConfig;
