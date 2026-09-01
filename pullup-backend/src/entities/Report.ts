import { Entity, PrimaryGeneratedColumn, Column, ManyToOne, CreateDateColumn } from 'typeorm';
import { User } from './User';

export enum ReportTargetType {
  USER = 'user',
  POST = 'post',
  PHOTO = 'photo'
}

@Entity()
export class Report {
  @PrimaryGeneratedColumn()
  id!: number;

  @ManyToOne(() => User)
  reporter!: User;

  @Column({ type: 'enum', enum: ReportTargetType })
  targetType!: ReportTargetType;

  @Column()
  targetId!: number;

  @Column()
  reason!: string;

  @Column({ type: 'text', nullable: true })
  details!: string | null;

  @CreateDateColumn()
  createdAt!: Date;
}