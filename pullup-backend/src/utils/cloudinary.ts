import { v2 as cloudinary } from 'cloudinary';

cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
});

export const uploadImage = async (fileBuffer: Buffer, folder: string): Promise<string> => {
  return new Promise((resolve, reject) => {
    cloudinary.uploader.upload_stream(
      {
        folder,
        moderation: 'aws_rek:explicit_nudity:0.7,violence:0.6,drugs:0.6,visually_disturbing:0.6,hate_symbols:0.6,alcohol:0.95,tobacco:0.95,rude_gestures:0.8'
      },
      (error, result) => {
        if (error) {
          reject(error);
          return;
        }
        const moderationData = result?.moderation?.[0] as { status?: string } | undefined;
        const status = moderationData?.status;
        if (status === 'rejected') {
          reject(new Error('Image rejected: contains inappropriate content'));
        } else {
          if (status !== 'approved') {
            console.warn(`Moderation status unclear (${status ?? 'none'}) for upload in folder: ${folder}`);
          }
          resolve(result!.secure_url);
        }
      }
    ).end(fileBuffer);
  });
};

export default cloudinary;