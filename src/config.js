// Everything you might want to change lives here.
export const TIMEZONE = 'Australia/Sydney';

export const LOCATION = {
  name: 'West Ryde',
  latitude: -33.807,
  longitude: 151.09,
};

// Station names are looked up with the TfNSW stop finder, so no stop IDs need to be hard-coded.
// To pin a station to a known ID, set its `id`.
export const ORIGIN = { name: 'West Ryde Station', id: process.env.TFNSW_ORIGIN_ID || null };
export const DESTINATIONS = [
  { label: 'Town Hall', name: 'Town Hall Station', id: process.env.TFNSW_TOWNHALL_ID || null },
  { label: 'Wynyard', name: 'Wynyard Station', id: process.env.TFNSW_WYNYARD_ID || null },
];

// How many departures to show for each destination.
export const TRAINS_PER_DESTINATION = 3;

// Kindle Paperwhite 5 screen, portrait.
export const WIDTH = 1236;
export const HEIGHT = 1648;
