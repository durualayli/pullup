import { Entity, PrimaryGeneratedColumn, CreateDateColumn, ManyToOne, Column } from 'typeorm';
import { User } from './User';

export enum FriendshipStatus {
  PENDING = 'pending',
  ACCEPTED = 'accepted'
}

@Entity()
export class Friendship {
  @PrimaryGeneratedColumn()
  id!: number;

  @ManyToOne(() => User)
  requester!: User;

  @ManyToOne(() => User)
  receiver!: User;

  @Column({
    type: 'enum',
    enum: FriendshipStatus,
    default: FriendshipStatus.PENDING
  })
  status!: FriendshipStatus;

  @CreateDateColumn()
  createdAt!: Date;
}