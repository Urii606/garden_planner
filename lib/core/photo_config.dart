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
    'https://images.unsplash.com/photo-1592841200221-a6898f307baa?w=800',
    'https://images.unsplash.com/photo-1416879595882-3373a0480b5b?w=800',
    'https://images.unsplash.com/photo-1463320726281-696a485928c7?w=800',
    'https://images.unsplash.com/photo-1459411552884-841db9b3cc2a?w=800',
  ];
  static const avatars = [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=300',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=300',
    'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=300',
    'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=300',
  ];
}
