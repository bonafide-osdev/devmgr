// This code is, as far as I can see, entirely C :-/

#include "loader.h"
#include "os.h"
#include "diag.h"

// How long to wait for a driver to start, in hundredths of a second
#define DRIVER_WAIT 1000
#define DRIVER_POLL 10

device_t load_driver(const char * name) {
	// The kernel starts all the programs, drivers too, at about the same time
	// as this: the driver has started once it has set its IPC name
	for (unsigned waited = 0; waited < DRIVER_WAIT; waited += DRIVER_POLL) {
		device_t driver = find_ipc_name(name);
		if (driver != INVALID_PID) return driver;
		thread_sleep(DRIVER_POLL);
	}

	dprintf("Couldn't find driver %s\n", name);
	return INVALID_PID;
}
