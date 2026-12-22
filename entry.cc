// This is a bad first implementation of devmgr
// with only the new_device function working

#include "stdio.h"
#include "finder.h"
#include "loader.h"
#include "locks.h"
#include "diag.h"
#include "devmgr/devmgr_ipc.h"
#include "os.h"
#include <list>

struct loadingDevice {
	device_t driver;
	device_t notifyOnLoad;
};

// A list of devices which are being added at the moment.
// Should really be a balancing tree, and information about devices
// should probably still be kept once they've been loaded.
std::list<loadingDevice> loadingQueue;

// Threads are only created here for long blocking operations
// (like, potentially, loading a driver).
// So a big global lock is hopefully OK.
lock structure_lock;

extern "C" void entry() {
	// We get:
	//  new_device requests
	//  new_device startup status
	// States for each client:
	//  Waiting for driver to load
	//  Waiting for device to be added
	
	set_ipc_name("devmgr");
	
	dprintf("Adding predefined devices...");
	
	struct hash_entry init_hash;
	hash_t devname = hash_str(0, "PCI bus");
	devmgr_request init_r;
	if (!find_driver(devname, &init_hash)) {
		dprintf("failed.\n");
		return;
	}

	init_hash.driver = load_driver(init_hash.name);
				
	if (init_hash.driver == INVALID_PID) {
		dprintf("failed.\n");
		return;
	}
				
	init_r.all.new_device.parent = INVALID_PID;
	init_r.all.new_device.yourself = init_hash.driver;
	init_r.all.new_device.driver = devname;
	init_r.all.new_device.device_type = init_hash.device_type;
	init_r.all.new_device.size = sizeof(init_r);
				
	post_ipc(init_hash.driver, code_new_device, &init_r, sizeof(init_r), NULL, 0);
	
	dprintf(" done.\n");
	
	// (the kernel starts all the programs: there are none left to launch)

	while(1) {
		char buffer[1024];
		devmgr_request * r = reinterpret_cast<devmgr_request *>(
			&buffer[0]);
		std::list<loadingDevice>::iterator i;
		
		struct ipc_mesg ipc_in = {};
		ipc_in.to = INVALID_PID;
		ipc_in.copy_data = buffer;
		ipc_in.copy_length = sizeof(buffer);
		receive_ipc(&ipc_in);
		pid_t sender = ipc_in.to;
		u32 code = ipc_in.message;
		
		switch(code) {
			case code_new_device:
				if (sender != r->all.new_device.parent)
					break;
					
				if (r->all.new_device.size > 1024)
					break;
					
				// We should create a new thread here
				struct hash_entry hash;

				if (!find_driver(r->all.new_device.driver, &hash)) {
					device_t result = INVALID_PID;
					post_ipc(sender, code_new_result, &result, sizeof(result), NULL, 0);
					break;
				}
				
				hash.driver = load_driver(hash.name);
				
				if (hash.driver == INVALID_PID) {
					device_t result = INVALID_PID;
					post_ipc(sender, code_new_result, &result, sizeof(result), NULL, 0);
					break;
				}
				
				r->all.new_device.yourself = hash.driver;
				r->all.new_device.device_type = hash.device_type;
				
				post_ipc(hash.driver, code_new_device, r, r->all.new_device.size, NULL, 0);
				grab_lock(&structure_lock);
				loadingDevice dev;
				dev.driver = hash.driver;
				dev.notifyOnLoad = sender;
				loadingQueue.push_back(dev);
				release_lock(&structure_lock);
				
				break;
				
			case code_new_success:
			case code_new_failure:
				// Check that the driver is OK
				if (sender != r->all.myself)
					break;
				
				// Look for the device in the list
				grab_lock(&structure_lock);
				
				i = loadingQueue.begin();
				while(i != loadingQueue.end() &&
					(*i).driver != r->all.myself)
						i++;
						
				if (i != loadingQueue.end()) {
					device_t notify = (*i).notifyOnLoad;
					device_t result;
					
					if (code == code_new_success)
						result = (*i).driver;
					else
						result = INVALID_PID;
					if (notify != INVALID_PID)
						post_ipc(notify, code_new_result,
							&result, sizeof(result), NULL, 0);
							
					loadingQueue.erase(i);
				}
				
				release_lock(&structure_lock);
				break;
			
			default:
				dprintf("Warning: devmgr received unknown IPC\n");
		}
	}
}
