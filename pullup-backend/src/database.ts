import { DataSource } from 'typeorm';
import { Post } from './entities/Post';
import { User } from './entities/User';
import { Attendance } from './entities/Attendance';
import { Friendship } from './entities/Friendship';
import { Group } from './entities/Group';
import { GroupMember } from './entities/GroupMember';
import dotenv from 'dotenv';
import { PullUpPhoto } from './entities/PullUpPhoto';
import { Reaction } from './entities/Reaction';
import { Report } from './entities/Report';
import { Block } from './entities/Block';

dotenv.config();

export const AppDataSource = new DataSource({
  type: 'postgres',
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT),
  username: process.env.DB_USERNAME,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  synchronize: process.env.NODE_ENV !== 'production',
  entities: [Post, User, Attendance, Friendship, Group, GroupMember, PullUpPhoto, Reaction, Report, Block],
});