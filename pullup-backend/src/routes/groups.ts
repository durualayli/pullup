import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { Group } from '../entities/Group';
import { GroupMember } from '../entities/GroupMember';
import { User } from '../entities/User';
import { Post } from '../entities/Post';
import { authenticate, AuthRequest } from '../middleware/auth';
import { io } from '../index';

const router = Router();

// GET my groups - only ones user creates
router.get('/', authenticate, async (req: AuthRequest, res: Response) => {
  const groups = await AppDataSource.getRepository(Group).find({
    where: { creator: { id: req.userId }, isDeleted: false },
    relations: { creator: true, members: { user: true } }
  });
  res.json(groups);
});

// CREATE group
router.post('/', authenticate, async (req: AuthRequest, res: Response) => {
  const { name, memberIds, imageUrl } = req.body;

  const creator = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!creator) {
    res.status(404).json({ message: 'User not found' }); return;
  }

  const group = AppDataSource.getRepository(Group).create({
    name,
    creator,
    imageUrl: imageUrl || null
  });
  await AppDataSource.getRepository(Group).save(group);

  const creatorMember = AppDataSource.getRepository(GroupMember).create({ group, user: creator });
  await AppDataSource.getRepository(GroupMember).save(creatorMember);

  if (memberIds && memberIds.length > 0) {
    for (const memberId of memberIds) {
      const user = await AppDataSource.getRepository(User).findOneBy({ id: memberId });
      if (user) {
        const member = AppDataSource.getRepository(GroupMember).create({ group, user });
        await AppDataSource.getRepository(GroupMember).save(member);
      }
    }
  }

  const fullGroup = await AppDataSource.getRepository(Group).findOne({
    where: { id: group.id },
    relations: { creator: true, members: { user: true } }
  });

  res.json(fullGroup);
});

// UPDATE group (name + image)
router.put('/:groupId', authenticate, async (req: AuthRequest, res: Response) => {
  const group = await AppDataSource.getRepository(Group).findOne({
    where: { id: Number(req.params.groupId) },
    relations: { creator: true, members: { user: true } }
  });

  if (!group) { res.status(404).json({ message: 'Group not found' }); return; }
  if (group.creator.id !== req.userId) { res.status(403).json({ message: 'Only the creator can edit the group' }); return; }

  const { name, imageUrl } = req.body;
  if (name) group.name = name;
  if (imageUrl !== undefined) group.imageUrl = imageUrl;
  await AppDataSource.getRepository(Group).save(group);

  const fullGroup = await AppDataSource.getRepository(Group).findOne({
    where: { id: group.id },
    relations: { creator: true, members: { user: true } }
  });

  res.json(fullGroup);
});

// ADD member
router.post('/:groupId/members', authenticate, async (req: AuthRequest, res: Response) => {
  const group = await AppDataSource.getRepository(Group).findOne({
    where: { id: Number(req.params.groupId) },
    relations: { creator: true }
  });

  if (!group) { res.status(404).json({ message: 'Group not found' }); return; }
  if (group.creator.id !== req.userId) { res.status(403).json({ message: 'Only the creator can add members' }); return; }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.body.userId });
  if (!user) { res.status(404).json({ message: 'User not found' }); return; }

  const existing = await AppDataSource.getRepository(GroupMember).findOne({
    where: { group: { id: group.id }, user: { id: user.id } }
  });
  if (existing) { res.status(400).json({ message: 'Already a member' }); return; }

  const member = AppDataSource.getRepository(GroupMember).create({ group, user });
  await AppDataSource.getRepository(GroupMember).save(member);
  res.json({ message: 'Member added' });

  const groupPosts = await AppDataSource.getRepository(Post).find({
    where: { group: { id: group.id } },
    relations: { 
        author: true, 
        attendees: { user: true }, 
        group: { creator: true, members: { user: true } } 
    }
});

io.to(`user_${user.id}`).emit('added_to_group', { 
    groupId: group.id,
    posts: groupPosts
});
});

// REMOVE member
router.delete('/:groupId/members/:userId', authenticate, async (req: AuthRequest, res: Response) => {
  const group = await AppDataSource.getRepository(Group).findOne({
    where: { id: Number(req.params.groupId) },
    relations: { creator: true }
  });

  if (!group) { res.status(404).json({ message: 'Group not found' }); return; }
  if (group.creator.id !== req.userId) { res.status(403).json({ message: 'Only the creator can remove members' }); return; }

  const membership = await AppDataSource.getRepository(GroupMember).findOne({
    where: { group: { id: group.id }, user: { id: Number(req.params.userId) } }
  });

  if (!membership) { res.status(404).json({ message: 'Member not found' }); return; }

  await AppDataSource.getRepository(GroupMember).remove(membership);
  res.json({ message: 'Member removed' });

  io.to(`user_${req.params.userId}`).emit('removed_from_group', { groupId: group.id });
});

// DELETE group (soft delete)
router.delete('/:groupId', authenticate, async (req: AuthRequest, res: Response) => {
  const group = await AppDataSource.getRepository(Group).findOne({
    where: { id: Number(req.params.groupId) },
    relations: { creator: true, members: { user: true } }
  });

  if (!group) { res.status(404).json({ message: 'Group not found' }); return; }
  if (group.creator.id !== req.userId) { res.status(403).json({ message: 'Only the creator can delete the group' }); return; }

  group.isDeleted = true;
  await AppDataSource.getRepository(Group).save(group);
  res.json({ message: 'Group deleted' });
});

export default router;