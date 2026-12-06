import mapboxgl from 'mapbox-gl';

export type MapPoint = { lat: number; lng: number };
export type MapSearchResult = MapPoint & { id: string; label: string };

const token = import.meta.env.VITE_MAPBOX_ACCESS_TOKEN || '';

export function configureMapbox() {
  if (!token) throw new Error('Mapbox is not configured. Add VITE_MAPBOX_ACCESS_TOKEN to the deployment environment.');
  mapboxgl.accessToken = token;
  return mapboxgl;
}

export async function reverseGeocode(point: MapPoint): Promise<string> {
  if (!token) return `${point.lat.toFixed(5)}, ${point.lng.toFixed(5)}`;
  const url = new URL(`https://api.mapbox.com/search/geocode/v6/reverse`);
  url.search = new URLSearchParams({ longitude: String(point.lng), latitude: String(point.lat), access_token: token, language: 'en' }).toString();
  const response = await fetch(url);
  if (!response.ok) throw new Error('Mapbox could not find this address.');
  const data = await response.json();
  return data.features?.[0]?.properties?.full_address || data.features?.[0]?.properties?.name || `${point.lat.toFixed(5)}, ${point.lng.toFixed(5)}`;
}

export async function searchAddresses(query: string): Promise<MapSearchResult[]> {
  if (!token) throw new Error('Mapbox is not configured.');
  const url = new URL('https://api.mapbox.com/search/geocode/v6/forward');
  url.search = new URLSearchParams({ q: query, country: 'NG', language: 'en', limit: '6', access_token: token }).toString();
  const response = await fetch(url);
  if (!response.ok) throw new Error('Mapbox address search failed. Please try again.');
  const data = await response.json();
  return (data.features || []).map((feature: any) => ({
    id: String(feature.id),
    lng: Number(feature.geometry.coordinates[0]),
    lat: Number(feature.geometry.coordinates[1]),
    label: feature.properties?.full_address || feature.properties?.name || query
  }));
}

export async function getDrivingRoute(origin: MapPoint, destination: MapPoint) {
  if (!token) throw new Error('Mapbox is not configured.');
  const coordinates = `${origin.lng},${origin.lat};${destination.lng},${destination.lat}`;
  const url = `https://api.mapbox.com/directions/v5/mapbox/driving/${coordinates}?geometries=geojson&overview=full&steps=false&access_token=${encodeURIComponent(token)}`;
  const response = await fetch(url);
  if (!response.ok) throw new Error('Mapbox could not calculate this route.');
  const data = await response.json();
  const route = data.routes?.[0];
  if (!route) throw new Error('No driving route was found.');
  return { geometry: route.geometry, distanceKm: route.distance / 1000, durationMinutes: route.duration / 60 };
}
