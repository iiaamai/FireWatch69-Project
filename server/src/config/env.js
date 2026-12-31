export function getEnv() {
  const nodeEnv = process.env.NODE_ENV ?? "development";
  const isProd = nodeEnv === "production";
  const port = Number(process.env.PORT);

  const jwtAccessSecret =
    process.env.JWT_ACCESS_SECRET ||
    (isProd ? undefined : "dev-access-secret-change-me");

  if (!jwtAccessSecret) {
    throw new Error("JWT_ACCESS_SECRET is required when NODE_ENV=production");
  }

  const webOrigin = (process.env.WEB_ORIGIN || "")
    .split(",")
    .map((origin) => origin.trim())
    .filter(Boolean);

  return {
    nodeEnv,
    isProd,
    isTest: nodeEnv === "test",
    port: Number.isFinite(port) && port > 0 ? port : 3000,
    mongoUri:
      process.env.MONGODB_URI ||
      process.env.MONGO_URI ||
      "mongodb://localhost:27017/aurellano-firewatch69",
    jwtAccessSecret,
    jwtAccessExpiresIn: process.env.JWT_ACCESS_EXPIRES_IN || "1h",
    jwtRefreshExpiresIn: process.env.JWT_REFRESH_EXPIRES_IN || "7d",
    refreshCookieName: process.env.REFRESH_COOKIE_NAME || "fw69_refresh",
    webOrigin,
    logLevel: process.env.LOG_LEVEL || "info",
    livekitUrl: process.env.LIVEKIT_URL,
    livekitApiKey: process.env.LIVEKIT_API_KEY,
    livekitApiSecret: process.env.LIVEKIT_API_SECRET,
    firebaseProjectId: process.env.FIREBASE_PROJECT_ID,
    firebaseClientEmail: process.env.FIREBASE_CLIENT_EMAIL,
    firebasePrivateKey: process.env.FIREBASE_PRIVATE_KEY,
  };
}
