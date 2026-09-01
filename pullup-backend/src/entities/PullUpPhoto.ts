import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn, ManyToOne, OneToMany } from 'typeorm';
import { User } from './User';
import { Post } from './Post';
import { Reaction } from './Reaction';

@Entity('pull_up_photos')
export class PullUpPhoto {
  @PrimaryGeneratedColumn()
  id!: number;

  @Column()
  frontImageUrl!: string;

  @Column()
  backImageUrl!: string;

  @ManyToOne(() => User)
  author!: User;

  @ManyToOne(() => Post, { nullable: true, onDelete: 'SET NULL' })
  post!: Post | null;

  @OneToMany(() => Reaction, reaction => reaction.photo)
  reactions!: Reaction[];

  @CreateDateColumn()
  createdAt!: Date;
}