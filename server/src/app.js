import express from 'express';
import cors from 'cors';
import cookieParser from 'cookie-parser';
import morgan from 'morgan';
import routes from './routes/index.js';
import { getRoot, getHealth } from './controllers/healthController.js';
import { notFound } from './middleware/notFound.js';
import { errorHandler } from './middleware/errorHandler.js';
import { getEnv } from './config/env.js';

const { webOrigin, isTest } = getEnv();

const app = express();

app.use(
  cors({
    origin: webOrigin.length > 0 ? webOrigin : true,
    credentials: true,
  }),
);
app.use(cookieParser());
app.use(express.json());

if (!isTest) {
  app.use(morgan('dev'));
}

app.get('/', getRoot);
app.get('/health', getHealth);
app.use('/api', routes);
app.use(notFound);
app.use(errorHandler);

export default app;
