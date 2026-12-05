import { describe, expect, it } from "vitest";
import { readAppEnv } from "./env";

describe("fixture environment", () => {
  it("defaults to fixtures off and accepts an explicit false", () => {
    expect(readAppEnv({ NODE_ENV: "development" }).demoMode).toBe(false);
    expect(readAppEnv({ DEMO_MODE: "false", NODE_ENV: "production" }).demoMode).toBe(false);
  });

  it.each(["development", "test"])("allows explicit opt-in in %s", (NODE_ENV) => {
    expect(readAppEnv({ DEMO_MODE: "true", NODE_ENV }).demoMode).toBe(true);
  });

  it.each(["production", "staging", undefined])("rejects opt-in in %s", (NODE_ENV) => {
    expect(() => readAppEnv({ DEMO_MODE: "true", NODE_ENV })).toThrow(
      "DEMO_MODE can only be enabled in development or tests.",
    );
  });

  it.each(["", "TRUE", "1", "unexpected"])("rejects invalid values (%j)", (DEMO_MODE) => {
    expect(() => readAppEnv({ DEMO_MODE, NODE_ENV: "development" })).toThrow(
      'DEMO_MODE must be "true" or "false" when set.',
    );
  });
});
