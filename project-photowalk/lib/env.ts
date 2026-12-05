interface AppEnvironment {
  DEMO_MODE?: string;
  NODE_ENV?: string;
}

export function readAppEnv({ DEMO_MODE, NODE_ENV }: AppEnvironment) {
  if (DEMO_MODE !== undefined && DEMO_MODE !== "true" && DEMO_MODE !== "false") {
    throw new Error('DEMO_MODE must be "true" or "false" when set.');
  }

  const demoMode = DEMO_MODE === "true";

  if (demoMode && NODE_ENV !== "development" && NODE_ENV !== "test") {
    throw new Error("DEMO_MODE can only be enabled in development or tests.");
  }

  return { demoMode };
}
