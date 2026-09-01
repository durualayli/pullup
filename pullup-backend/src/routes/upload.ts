import { Router, Response } from 'express';
import multer from 'multer';
import { uploadImage } from '../utils/cloudinary';
import { authenticate, AuthRequest } from '../middleware/auth';

const router = Router();
const upload = multer({ storage: multer.memoryStorage() });

router.post('/', authenticate, upload.single('image'), async (req: AuthRequest, res: Response) => {
  if (!req.file) {
    res.status(400).json({ message: 'No image provided' });
    return;
  }

  const folder = req.query.folder as string || 'pullup';
  try {
    const url = await uploadImage(req.file.buffer, folder);
    res.json({ url });
  } catch (error: any) {
    res.status(400).json({ message: error.message || 'Image upload failed' });
  }
});

export default router;