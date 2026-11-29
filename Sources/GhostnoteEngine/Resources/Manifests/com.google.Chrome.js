// Returns the address of the active tab of the front Chrome window as the page scope.
JSON.stringify([{ level: "page", url: Application("Google Chrome").windows[0].activeTab().url() }]);
