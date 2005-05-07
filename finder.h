//
// Hash table functions
//

#ifndef finder_h
#define finder_h

#include "devmgr/devmgr.h"
#include "os.h"

struct hash_entry {
	const char * name;
	unsigned device_type;
	thread_num driver;
};

bool find_driver(hash_t id, struct hash_entry * entry);

#endif
