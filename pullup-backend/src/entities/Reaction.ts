import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn, ManyToOne } from 'typeorm';
import { User } from './User';
import { Post } from './Post';
import { PullUpPhoto } from './PullUpPhoto';

@Entity('reactions')
export class Reaction {
  @PrimaryGeneratedColumn()
  id!: number;

  @Column()
  emoji!: string;

  @ManyToOne(() => User, { nullable: true, onDelete: 'SET NULL' })
user!: User | null;

  @ManyToOne(() => Post, { nullable: true, onDelete: 'CASCADE' })
  post!: Post | null;

  @ManyToOne(() => PullUpPhoto, { nullable: true, onDelete: 'CASCADE' })
  photo!: PullUpPhoto | null;

  @CreateDateColumn()
  createdAt!: Date;
}