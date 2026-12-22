//
// These are functions to load device drivers
//

#ifndef loader_h
#define loader_h

#include "devmgr/devmgr.h"

// Find the driver with the name associated with it in the hash table, waiting
// for it to start. INVALID_PID if it doesn't.
device_t load_driver(const char * name);

#endif
