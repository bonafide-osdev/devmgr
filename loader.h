//
// These are functions to load device drivers
//

#ifndef loader_h
#define loader_h

#include "types.h"

// Load a driver from the name associated with it in the hash table
thread_num load_driver(const char * name);

#endif
