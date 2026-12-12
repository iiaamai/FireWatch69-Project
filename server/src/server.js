import 'dotenv/config';
import { createServer } from 'node:http';
import { Server } from 'socket.io';
import app from './app.js';
import { getEnv } from './config/env.js';
import { getServerMapBounds } from './config/mapBounds.js';
import { connectDb } from './config/db.js';
import { initSockets } from './sockets/index.js';
import { setIo } from './sockets/realtime.js';

const { port, nodeEnv, webOrigin } = getEnv();

async function start() {
  getServerMapBounds();
  try {
    await connectDb();
    console.log('Connected to MongoDB');
  } catch (err) {
    console.error('Failed to connect to MongoDB:', err.message);
    process.exit(1);
  }

  const httpServer = createServer(app);
  const io = new Server(httpServer, {
    cors: {
      origin: webOrigin.length > 0 ? webOrigin : true,
    },
  });
  initSockets(io);
  setIo(io);

  httpServer.listen(port, () => {
    console.log(`Server listening on port ${port} (${nodeEnv})`);
  });
}

start();
