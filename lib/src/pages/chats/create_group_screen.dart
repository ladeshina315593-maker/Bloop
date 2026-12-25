
import 'package:flutter/material.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final TextEditingController groupNameController =
      TextEditingController();
  final TextEditingController searchController =
      TextEditingController();

  final List<Map<String, dynamic>> users = [
    {
      'name': 'Olivia Smith',
      'username': '@oliviasmith',
      'avatar': 'OS',
      'selected': false,
    },
    {
      'name': 'Ethan Brown',
      'username': '@ethanbrown',
      'avatar': 'EB',
      'selected': false,
    },
    {
      'name': 'Ava Johnson',
      'username': '@avajohnson',
      'avatar': 'AJ',
      'selected': false,
    },
    {
      'name': 'Lucas Martin',
      'username': '@lucasmartin',
      'avatar': 'LM',
      'selected': false,
    },
    {
      'name': 'Isabella Wilson',
      'username': '@isabellawilson',
      'avatar': 'IW',
      'selected': false,
    },
    {
      'name': 'Noah Williams',
      'username': '@noahwilliams',
      'avatar': 'NW',
      'selected': false,
    },
  ];

  String searchQuery = '';

  List<Map<String, dynamic>> get filteredUsers {
    return users.where((user) {
      final name = user['name'].toString().toLowerCase();
      final username = user['username'].toString().toLowerCase();
      final query = searchQuery.toLowerCase();

      return name.contains(query) || username.contains(query);
    }).toList();
  }

  int get selectedCount =>
      users.where((user) => user['selected'] == true).length;

  void toggleUser(Map<String, dynamic> user) {
    setState(() {
      user['selected'] = !(user['selected'] as bool);
    });
  }

  void createGroup() {
    final groupName = groupNameController.text.trim();

    if (groupName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name.')),
      );
      return;
    }

    if (selectedCount < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least two people for your group.'),
        ),
      );
      return;
    }

    final selectedUsers = users
        .where((user) => user['selected'] == true)
        .map((user) => user['name'].toString())
        .toList();

    Navigator.pop(context, {
      'name': groupName,
      'members': selectedUsers,
    });
  }

  @override
  void dispose() {
    groupNameController.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleUsers = filteredUsers;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Create Group',
          style: TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            child: TextField(
              controller: groupNameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'Enter group name',
                prefixIcon: const Icon(
                  Icons.groups_outlined,
                  color: Colors.black54,
                ),
                filled: true,
                fillColor: const Color(0xFFF5F5F5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search people',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: const Color(0xFFF5F5F5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Row(
              children: [
                const Text(
                  'Add Members',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '$selectedCount selected',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: visibleUsers.isEmpty
                ? const Center(
                    child: Text(
                      'No people found',
                      style: TextStyle(color: Colors.black54),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: visibleUsers.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final user = visibleUsers[index];
                      final isSelected =
                          user['selected'] as bool;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () => toggleUser(user),
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: const Color(0xFFEAEAEA),
                          child: Text(
                            user['avatar'],
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          user['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          user['username'],
                          style: const TextStyle(
                            color: Colors.black54,
                          ),
                        ),
                        trailing: Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: isSelected
                              ? Colors.black
                              : Colors.black38,
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: createGroup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Create Group ($selectedCount)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
