import 'package:flutter/material.dart';
import 'create_profile_screen.dart';
import 'package:country_picker/country_picker.dart';

class CountrySelectScreen extends StatefulWidget {
  const CountrySelectScreen({super.key});

  @override
  State<CountrySelectScreen> createState() =>
      _CountrySelectScreenState();
}

class _CountrySelectScreenState extends State<CountrySelectScreen> {
  Country? selectedCountry;

  void openCountryPicker() {
    showCountryPicker(
      context: context,
      showPhoneCode: true,
      showWorldWide: false,
      countryListTheme: CountryListThemeData(
        backgroundColor: Colors.white,
        textStyle: const TextStyle(
          color: Colors.black,
          fontSize: 15,
        ),
        searchTextStyle: const TextStyle(
          color: Colors.black,
          fontSize: 15,
        ),
        inputDecoration: InputDecoration(
          hintText: 'Search country',
          prefixIcon: const Icon(
            Icons.search,
            color: Colors.black54,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        bottomSheetHeight: 550,
      ),
      onSelect: (Country country) {
        setState(() {
          selectedCountry = country;
        });
      },
    );
  }

  void continueToNextStep() {
    if (selectedCountry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your country first.'),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateProfileScreen(
          selectedCountry: selectedCountry!.name,
          selectedCountryFlag: selectedCountry!.flagEmoji,
          selectedCountryPhoneCode: selectedCountry!.phoneCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.black,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 30),

              const Text(
                'Select Your Country',
                style: TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Choose your country to personalize your WAYV experience.',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 40),

              const Text(
                'Country',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),

              const SizedBox(height: 12),

              InkWell(
                onTap: openCountryPicker,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F7F7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFE5E5E5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: selectedCountry != null
                              ? Text(
                                  selectedCountry!.flagEmoji,
                                  style: const TextStyle(
                                    fontSize: 27,
                                  ),
                                )
                              : const Icon(
                                  Icons.public,
                                  color: Colors.black54,
                                  size: 24,
                                ),
                        ),
                      ),

                      const SizedBox(width: 13),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedCountry?.name ??
                                  'Choose your country',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: selectedCountry != null
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selectedCountry == null
                                    ? Colors.black45
                                    : Colors.black,
                              ),
                            ),

                            if (selectedCountry != null) ...[
                              const SizedBox(height: 5),
                              Text(
                                '+${selectedCountry!.phoneCode}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.black54,
                      ),
                    ],
                  ),
                ),
              ),

              if (selectedCountry != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${selectedCountry!.flagEmoji} '
                  '${selectedCountry!.name} '
                  '(+${selectedCountry!.phoneCode}) selected',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],

              const SizedBox(height: 12),

              const Text(
                'Tap above to search and select your country.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black45,
                ),
              ),

              const Spacer(),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: continueToNextStep,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 25),
            ],
          ),
        ),
      ),
    );
  }
}