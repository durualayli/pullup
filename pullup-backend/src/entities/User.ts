import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn, OneToMany } from 'typeorm';
import { Post } from './Post';

@Entity()
export class User {
  @PrimaryGeneratedColumn()
  id!: number;

  @Column({ unique: true })
  email!: string;

  @Column({ type: 'varchar', unique: true, nullable: true })
  username!: string | null;

  @Column({ type: 'varchar', nullable: true })
  appleId!: string | null;

  @Column({ type: 'varchar', nullable: true })
  googleId!: string | null;

  @Column({ type: 'varchar', select: false, nullable: true })
  password!: string | null;

  @Column({ nullable: true })
  name!: string;

  @Column({ default: false })
  isVerified!: boolean;

  @Column({ type: 'varchar', nullable: true, default: null })
  verificationToken!: string | null;

  @Column({ type: 'varchar', nullable: true, default: null })
  deviceToken: string | null = null;

  @Column({ type: 'text', nullable: true })
  profileImageUrl!: string | null;

  @Column({ nullable: true, default: 'UTC' })
  timezone!: string;

  @OneToMany(() => Post, post => post.author)
  posts!: Post[];

  @CreateDateColumn()
  createdAt!: Date;

  @Column({ type: 'varchar', nullable: true })
  resetToken!: string | null;

  @Column({ type: 'timestamp', nullable: true })
  resetTokenExpiry!: Date | null;

@ Column({ type: 'boolean', default: false })
  resetTokenVerified!: boolean;
}