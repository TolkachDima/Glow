/*
 * Stage F0 deliberately contains no executable code.
 *
 * Its only purpose is to prove that Glow can coexist with an app-local
 * framework whose executable has no .dylib suffix.  Do not add a constructor,
 * Objective-C runtime work, preferences, hooks, logging, or dependencies here.
 */
