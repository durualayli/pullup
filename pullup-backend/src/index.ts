import 'reflect-metadata';
import dotenv from 'dotenv';
dotenv.config();
import express from 'express';
import { createServer } from 'http';
import { Server } from 'socket.io';
import { AppDataSource } from './database';
import authRoutes from './routes/auth';
import postRoutes from './routes/posts';
import attendanceRoutes from './routes/attendance';
import friendRoutes from './routes/friends';
import groupRoutes from './routes/groups';
import uploadRoutes from './routes/upload';
import userRoutes from './routes/users';
import pullUpPhotosRouter from './routes/pullUpPhotos';
import streaksRouter from './routes/streaks';
import reactionsRouter from './routes/reactions';
import rateLimit from 'express-rate-limit';
import helmet from 'helmet';
import reportRoutes from './routes/reports';
import blockRoutes from './routes/blocks';

process.on('unhandledRejection', (reason) => {
  console.error('Unhandled promise rejection:', reason);
});

const app = express();
app.set('trust proxy', 1);
const httpServer = createServer(app);
export const io = new Server(httpServer, {
  cors: {
    origin: '*'
  }
});

const PORT = Number(process.env.PORT) || 3000;

app.use(helmet());
app.use(express.json({ limit: '10mb' }));

const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 500
});

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10
});

app.use(apiLimiter);
app.use('/auth/login', authLimiter);
app.use('/auth/signup', authLimiter);
app.use('/auth/forgot-password', authLimiter);
app.use('/auth', authRoutes);
app.use('/posts', postRoutes);
app.use('/posts', attendanceRoutes);
app.use('/friends', friendRoutes);
app.use('/groups', groupRoutes);
app.use('/upload', uploadRoutes);
app.use('/users', userRoutes);
app.use('/pullupphotos', pullUpPhotosRouter);
app.use('/streaks', streaksRouter);
app.use('/reactions', reactionsRouter);
app.use('/reports', reportRoutes);
app.use('/blocks', blockRoutes);

io.on('connection', (socket) => {

  socket.on('join', (userId: number) => {
    socket.join(`user_${userId}`);
  });

  socket.on('disconnect', () => {
  });
});

AppDataSource.initialize()
  .then(() => {
    console.log('Database connected!');
    httpServer.listen(PORT, () => {
      console.log(`Server running on port ${PORT}`);
    });
  })
  .catch((err) => {
    console.error('Database connection failed:', err);
  });