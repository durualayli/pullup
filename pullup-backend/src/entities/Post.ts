import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn, ManyToOne, OneToMany } from 'typeorm';
import { User } from './User';
import { Attendance } from './Attendance';
import { Group } from './Group';
import { Reaction } from './Reaction';

@Entity()
export class Post {
  @PrimaryGeneratedColumn()
  id!: number;

  @ManyToOne(() => User, user => user.posts)
  author!: User;

  @OneToMany(() => Attendance, attendance => attendance.post)
  attendees!: Attendance[];

  @OneToMany(() => Reaction, reaction => reaction.post)
  reactions!: Reaction[];

  @ManyToOne(() => Group, { nullable: true, eager: false })
  group!: Group | null;

  @Column()
  title!: string;

  @Column()
  time!: string;

  @Column({ default: 0 })
  going!: number;

  @Column({ default: false })
  isLocked!: boolean;

  @Column({ type: 'text', nullable: true })
  imageUrl!: string | null;

  @CreateDateColumn()
  createdAt!: Date;
}