import 'data.dart';

// Default account taken from the uploaded playlist.
const kDefaultSource = Source(
    id: 'default',
    name: 'القائمة الرئيسية',
    type: 'xtream',
    url: 'http://www.theking365tv.me:80',
    user: 'b4kymH2M5U',
    pass: '9940860370',
);

// Extra live channels that were in the uploaded playlist.
const List<Item> kExtraLive = [
  Item(kind: Kind.live, name: '|AR| SHAHID TOP CHEF FHD', url: 'https://cdxaws-ak.akamaized.net/v1/channel/Top-Chef/index_hls/3.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID TOP GUEAR FHD', url: 'https://shls-live-ak.akamaized.net/out/v1/07a6ab2d57b2453a91bbdd2d46b5865a/index_2.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID FEEL GOOD MOVIES FHD', url: 'https://cdxaws-ak.akamaized.net/v1/channel/Feel_Good_Movies/index_hls/3.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID RAMEZ FHD', url: 'https://cdxaws-ak.akamaized.net/v1/channel/Ramez/index_hls/3.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID NATURE TIME FHD', url: 'https://shls-live-ak.akamaized.net/out/v1/b06a89a463764d3688cda337d40dc5bf/index_1.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID ADEL EMAM FHD', url: 'https://shls-live-ak.akamaized.net/out/v1/8e2419c6c7494dbba478be025af490ee/index_1.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID BAB AL HARA FHD', url: 'https://shls-live-ak.akamaized.net/out/v1/948c54279b594944adde578c95f1d7d1/index_2.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| SHAHID WWE FHD', url: 'https://cdxaws-ak.akamaized.net/v1/channel/WWE/index_hls/3.m3u8', logo: '', group: 'قنوات إضافية'),
  Item(kind: Kind.live, name: '|AR| AL ARABIYA BUSINESS FHD', url: 'https://alarabiya-business-ak.akamaized.net/out/v1/126027fa2f8c4d19be4551b77ec08cbb/index_3.m3u8', logo: '', group: 'قنوات إضافية'),
];
