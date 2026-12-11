// Це публічний ключ клієнта, не service_role / secret key.
class PhotoConfig {
  static const url = 'https://uwkcbslcczgykclkyxsh.supabase.co';
  static const key = 'sb_publishable_GTTJE5OEirj146r6nREEJQ_tm1uAFaY';
  static const bucket = 'plant-photos';
  static String? resolve(String? photoUrl, String? path) {
    const prefix = 'supabase:plant-photos/';
    if (path?.startsWith(prefix) == true) {
      return '$url/storage/v1/object/public/$bucket/${path!.substring(prefix.length)}';
    }
    return photoUrl;
  }

  static const plants = [
    'https://images.unsplash.com/photo-1724605948220-ed4db553972d?w=800',
    'https://images.unsplash.com/photo-1588165171080-c89acfa5ee83?w=800',
    'https://images.unsplash.com/photo-1757892797773-dd669db9af90?w=800',
    'https://newfs.s3.amazonaws.com/taxon-images-1000s1000/Lamiaceae/ocimum-basilicum-le-kstarr3.jpg',
  ];
  static const avatars = [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=300',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=300',
    'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=300',
    'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=300',
  ];
}
