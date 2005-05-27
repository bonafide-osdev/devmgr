// This is a bad first implementation of devmgr
// with only the new_device function working

#include "stdio.h"
#include "finder.h"
#include "loader.h"
#include "locks.h"
#include "diag.h"
#include "devmgr/devmgr_ipc.h"
#include "elfload.h"
#include "os.h"
#include <list>

struct loadingDevice {
	thread_num driver;
	thread_num notifyOnLoad;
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
				
	if (init_hash.driver.pid == (pid_t)-1) {
		dprintf("failed.\n");
		return;
	}
				
	init_r.all.new_device.parent.pid = (pid_t)-1;
	init_r.all.new_device.parent.tid = (tid_t)-1;
	init_r.all.new_device.yourself = init_hash.driver;
	init_r.all.new_device.driver = devname;
	init_r.all.new_device.device_type = init_hash.device_type;
	init_r.all.new_device.size = sizeof(init_r);
				
	send_ipc(init_hash.driver, code_new_device, &init_r, sizeof(init_r), NULL, 0);
	
	dprintf(" done.\n");
	
	// Load all modules which haven't yet been launched (the kernel starts the
	// ones with the BFOS header: the rest are left to elfload)
	char name[16];
	size_t size;
	for (unsigned int i = 0; get_module_name(i, name, 16, &size); i++) {
		thread_sleep(100);
		if (size != 0) {
			dprintf("Launching %s...\n", name);
			
			block_ptr<char> area(size);
			thread_num new_thread;
			if (!area.valid()) continue;
			if (!map_module(i, area, size)) continue;
			if (elfload_ipc(area, size, &new_thread) != CODE_ELF_OK) continue;
		}
	}

	while(1) {
		u32 code;
		thread_num sender;
		char buffer[1024];
		devmgr_request * r = reinterpret_cast<devmgr_request *>(
			&buffer[0]);
		std::list<loadingDevice>::iterator i;
		
		receive_ipc(&sender, &code, buffer, 1024, NULL, 0);
		
		switch(code) {
			case code_new_device:
				if (sender.pid != r->all.new_device.parent.pid)
					break;
					
				if (r->all.new_device.size > 1024)
					break;
					
				// We should create a new thread here
				struct hash_entry hash;

				if (!find_driver(r->all.new_device.driver, &hash)) {
					thread_num result = {(pid_t)-1, (tid_t)-1};
					send_ipc(sender, code_new_result, &result, sizeof(thread_num), NULL, 0);
					break;
				}
				
				hash.driver = load_driver(hash.name);
				
				if (hash.driver.pid == (pid_t)-1) {
					thread_num result = {(pid_t)-1, (tid_t)-1};
					send_ipc(sender, code_new_result, &result, sizeof(thread_num), NULL, 0);
					break;
				}
				
				r->all.new_device.yourself = hash.driver;
				r->all.new_device.device_type = hash.device_type;
				
				send_ipc(hash.driver, code_new_device, r, r->all.new_device.size, NULL, 0);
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
				if (sender.pid != r->all.myself.pid)
					break;
				
				// Look for the device in the list
				grab_lock(&structure_lock);
				
				i = loadingQueue.begin();
				while(i != loadingQueue.end() &&
					(*i).driver.pid != r->all.myself.pid)
						i++;
						
				if (i != loadingQueue.end()) {
					thread_num notify = (*i).notifyOnLoad;
					thread_num result;
					
					if (code == code_new_success)
						result = (*i).driver;
					else {
						result.pid = (pid_t)-1;
						result.tid = (tid_t)-1;
					}
					if (notify.pid != (pid_t)-1)
						send_ipc(notify, code_new_result,
							&result, sizeof(thread_num), NULL, 0);
							
					loadingQueue.erase(i);
				}
				
				release_lock(&structure_lock);
				break;
			
			default:
				dprintf("Warning: devmgr received unknown IPC\n");
		}
	}
}
