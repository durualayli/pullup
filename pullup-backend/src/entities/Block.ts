import { Entity, PrimaryGeneratedColumn, ManyToOne, CreateDateColumn } from 'typeorm';
import { User } from './User';

@Entity()
export class Block {
  @PrimaryGeneratedColumn()
  id!: number;

  @ManyToOne(() => User)
  blocker!: User;

  @ManyToOne(() => User)
  blocked!: User;

  @CreateDateColumn()
  createdAt!: Date;
}