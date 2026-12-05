export const theme = {
  colors: { background:'#FFFFFF', primary:'#0E9F6E', primaryDark:'#087A54', text:'#111111', secondary:'#666666', muted:'#8A9299', border:'#E8ECEF', surface:'#F7F9F8', white:'#FFFFFF', warning:'#B7791F' },
  spacing: { xs:4, sm:8, md:12, lg:16, xl:24, xxl:32 },
  radius: { sm:10, md:12, card:16, pill:999 },
  typography: { body:14, caption:12, title:22, heading:28 },
} as const;
export type ZenzoraTheme = typeof theme;
