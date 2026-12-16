const universities = <Map<String, String>>[
  {'id': 'ug-gujrat', 'name': 'University of Gujrat', 'city': 'Gujrat'},
  {'id': 'pu-lahore', 'name': 'University of the Punjab', 'city': 'Lahore'},
  {'id': 'uet-lahore', 'name': 'UET Lahore', 'city': 'Lahore'},
  {'id': 'quaid-azam', 'name': 'Quaid-i-Azam University', 'city': 'Islamabad'},
  {'id': 'uet-taxila', 'name': 'UET Taxila', 'city': 'Taxila'},
  {'id': 'uaf-faisalabad', 'name': 'University of Agriculture Faisalabad', 'city': 'Faisalabad'},
];

const roomTypes = <String, String>{'single': 'Single room', 'shared': 'Shared room', 'apartment': 'Apartment', 'hostel': 'Hostel'};
const genderRules = <String, String>{'any': 'Any student', 'boys': 'Boys only', 'girls': 'Girls only'};
const sortOptions = <String, String>{
  'newest': 'Newest first',
  'price_asc': 'Price: low to high',
  'price_desc': 'Price: high to low',
  'distance': 'Nearest to campus',
  'popular': 'Most viewed',
};

const facilityOptions = ['Wi-Fi', 'Water', 'Electricity backup', 'Kitchen', 'Laundry', 'Furnished', 'Security', 'Parking'];
