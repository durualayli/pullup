import { Entity, PrimaryGeneratedColumn, ManyToOne, CreateDateColumn } from 'typeorm';
import { User } from './User';
import { Group } from './Group';

@Entity()
export class GroupMember {
  @PrimaryGeneratedColumn()
  id!: number;

  @ManyToOne(() => Group, group => group.members)
  group!: Group;

  @ManyToOne(() => User)
  user!: User;

  @CreateDateColumn()
  createdAt!: Date;
}