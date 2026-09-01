import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn, ManyToOne, OneToMany } from 'typeorm';
import { User } from './User';
import { GroupMember } from './GroupMember';

@Entity('groups')
export class Group {
  @PrimaryGeneratedColumn()
  id!: number;

  @Column()
  name!: string;

  @Column({ type: 'varchar', nullable: true, default: null })
  imageUrl!: string | null;

  @Column({ default: false })
  isDeleted!: boolean;

  @ManyToOne(() => User)
  creator!: User;

  @OneToMany(() => GroupMember, member => member.group)
  members!: GroupMember[];

  @CreateDateColumn()
  createdAt!: Date;
}