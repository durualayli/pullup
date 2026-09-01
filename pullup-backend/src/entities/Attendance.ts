import { Entity, PrimaryGeneratedColumn, CreateDateColumn, ManyToOne, Column } from 'typeorm';
import { User } from './User';
import { Post } from './Post';

@Entity()
export class Attendance {
  @PrimaryGeneratedColumn()
  id!: number;

  @Column({ default: false })
  isDone!: boolean;

  @ManyToOne(() => User, { eager: true })
  user!: User;

  @ManyToOne(() => Post, post => post.attendees)
  post!: Post;

  @CreateDateColumn()
  createdAt!: Date;
}