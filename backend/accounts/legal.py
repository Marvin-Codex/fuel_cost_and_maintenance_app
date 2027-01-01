"""The legal documents, in one place. The web site and the mobile app both render what this serves,
so they can never disagree. Bump LEGAL_VERSION whenever any document changes in a way people must
agree to again; registration stores the version each person accepted.

Lines starting with "- " are bullet points. Everything else is a paragraph."""
from django.conf import settings

LEGAL_VERSION = '2027-01-04'
LEGAL_UPDATED = '4 January 2027'


def _contact():
    return getattr(settings, 'LEGAL_CONTACT_EMAIL', 'hello@fuelmaintenance.app')


def documents():
    c = _contact()
    return {
        'terms': {
            'title': 'Terms of Service',
            'summary': 'The rules for using FuelMaintenance: your account, your content, paid packages and what we expect from you.',
            'sections': [
                {'heading': '1. About these terms', 'body': [
                    'FuelMaintenance ("we", "us") provides a vehicle fuel, trip and maintenance management service through a mobile app and a website (the "Service"). By creating an account or using the Service you agree to these Terms, our Privacy Policy and our Community Guidelines. If you do not agree, do not create an account.',
                    'You must be at least 18 years old, or have the permission of a parent or guardian, to use the Service.']},
                {'heading': '2. Your account', 'body': [
                    '- Give accurate details and keep your password private. You are responsible for what happens under your account.',
                    '- Tell us promptly at ' + c + ' if you think someone else has accessed your account.',
                    '- One person, one account. Do not share logins; invite people to your organization instead.']},
                {'heading': '3. Your data and content', 'body': [
                    'You own the records you enter (vehicles, fuel, trips, service records) and the content you contribute (places, reviews, road reports, pictures and videos). You give us a licence to store, process, display and back up that content, and, for community contributions you choose to make, to show it to other users of the Service. The licence lasts while the content is on the Service and ends when it is deleted, except for copies kept in backups for a short period.',
                    'You promise that you have the right to share what you upload, that it is accurate to the best of your knowledge, and that it does not break the law or anyone else\'s rights.']},
                {'heading': '4. Using the Service', 'body': [
                    'You agree not to:',
                    '- track a vehicle or person without the owner\'s or person\'s consent;',
                    '- post false, misleading, abusive, unlawful or infringing content, or personal details of other people (for example faces, number plates or phone numbers that are not a business\'s public contact);',
                    '- try to access accounts, data or features you are not permitted to use, or probe, overload or disrupt the Service;',
                    '- copy, scrape or resell the Service or other users\' contributions;',
                    '- use the Service to do anything unlawful.',
                    'Trip, fuel and service figures and cost or consumption estimates are aids based on what you enter and on GPS data. They can be wrong. Do not rely on them for safety, legal, tax or financial decisions.',
                    'Do not use the app while driving in a way that distracts you. Road safety comes first.']},
                {'heading': '5. Community contributions and moderation', 'body': [
                    'Places, reviews, road reports, photos and videos you contribute to the community map may be seen by other users and are checked by our moderation team. We may hide, edit or remove content, and suspend or close accounts, that breaks these Terms or the Community Guidelines. If we hide your content you can appeal from the app or website. Read the Community Guidelines for details.']},
                {'heading': '6. Packages and payments', 'body': [
                    'You start on the Free package. Paid packages are described in the app and on the Billing page, with their price and what they include. A paid package starts only after your payment has been made and confirmed by us. Prices, features and limits of packages may change; a change does not affect a package period you have already paid for.',
                    'If a package ends or you downgrade, features and limits of the lower package apply. Your records stay yours, but some may become read-only or unavailable until you are within the limits of your package. Questions about a payment: ' + c + '.']},
                {'heading': '7. Availability', 'body': [
                    'The app is designed to work offline and synchronise when you are online. We work to keep the Service available but do not promise it will be uninterrupted or error-free. We may change or stop parts of the Service, with notice where we reasonably can.']},
                {'heading': '8. Suspension and ending your account', 'body': [
                    'We may suspend (for a set period or until further notice) or close an account that breaks these Terms or the Community Guidelines, that is used to harm others, or where we are required to by law. We will tell you why where we can. Suspended people cannot sign in until the suspension ends.',
                    'You may stop using the Service at any time. You can permanently delete your account and data yourself from your Profile. What is deleted and what is kept is explained in the Privacy Policy.']},
                {'heading': '9. Our responsibility', 'body': [
                    'The Service is provided "as is". To the extent the law allows, we are not liable for indirect or consequential loss, for loss of data or profit, or for decisions you make based on information in the Service. Nothing in these Terms limits liability that cannot be limited by law.']},
                {'heading': '10. Changes to these terms', 'body': [
                    'We may update these Terms. When we make a material change we will tell you in the app or by email and, where needed, ask you to accept the new version. Continuing to use the Service after a change takes effect means you accept it.']},
                {'heading': '11. Law and contact', 'body': [
                    'These Terms are governed by the laws of the Republic of Uganda, and the courts of Uganda have jurisdiction, without affecting any rights you have as a consumer under the law where you live.',
                    'Questions about these Terms: ' + c + '.']},
            ],
        },
        'privacy': {
            'title': 'Privacy Policy',
            'summary': 'What personal information we collect, why, who can see it, who we share it with, how long we keep it, and your rights.',
            'sections': [
                {'heading': '1. Who we are', 'body': [
                    'FuelMaintenance is the controller of the personal data described here. We handle personal data in line with the Data Protection and Privacy Act, 2019 of Uganda and other laws that apply to you. Contact us about privacy at ' + c + '.']},
                {'heading': '2. What we collect', 'body': [
                    '- Account details: username, email address, optional name, and your password (stored only as a one-way hash).',
                    '- Profile picture, if you add one.',
                    '- Vehicle and usage records you enter or record: vehicles, fuel purchases, service and maintenance records and reminders, odometer readings and trips, including the route you travelled (GPS points), start and end locations, times and distances.',
                    '- Tracker data, if you connect a GPS tracker or telematics device to your account.',
                    '- Community contributions: places, reviews, road reports, flags, suggested edits, and pictures and short videos you add, shown with your username where they are public.',
                    '- Billing information: the package you choose, payment reference details and the payment proof you upload (for example a screenshot of a mobile money confirmation).',
                    '- Enquiries: if you contact sales, the name, email, phone, organization and message you send, so we can reply. We keep them while we are handling your enquiry and for our business records after.',
                    '- Device and security information: device type and name, IP address, sign-in times, push notification token, and records of sessions, so you can see and sign out your devices and so we can protect accounts.',
                    '- Moderation records: reports made about content, our review decisions, appeals, and suspensions.',
                    '- Messages from us to you (notifications, announcements) and messages you send us.']},
                {'heading': '3. Why we use it', 'body': [
                    '- To provide the Service: keep your records, sync them between your devices, calculate costs and consumption, remind you of services, and show your trips and vehicles.',
                    '- To run the community map safely: show contributions, check them, handle reports and appeals, and stop abuse.',
                    '- To process payments and activate packages.',
                    '- To keep the Service secure, prevent fraud and misuse, and fix problems.',
                    '- To send you notifications you need (for example reminders, payment and moderation outcomes). You can control some notification types in the app.',
                    '- To improve the Service using aggregated usage and trip statistics.',
                    '- To meet legal obligations.',
                    'We use your data on these bases: to carry out our agreement with you, our legitimate interests in running and protecting the Service, your consent where we ask for it (for example, location access on your device), and legal obligation.']},
                {'heading': '4. Location', 'body': [
                    'The app uses your phone\'s location only when you record a trip or use the map, and only after you allow it on your device. Trip routes are saved to your account. You can turn location off in your device settings; features that need it will then not work.']},
                {'heading': '5. Who can see your information', 'body': [
                    '- Your vehicles, fuel, service and trip records are private to you and to the members of an organization you belong to, as that organization\'s roles allow.',
                    '- A trip is visible to others only if you create a share link, and only to people who have the link, until you stop sharing it.',
                    '- Vehicle pictures are visible only to people who can see that vehicle.',
                    '- Payment proofs are private. Only our payments reviewers can view them.',
                    '- Community contributions that have been approved are visible to everyone, with your username. Pictures and videos wait for a check before they appear.',
                    '- Our moderation and support staff can see what they need to do their work. Their access is limited by role and actions are logged.',
                    '- Other users never see who reported their content, and authors see "Moderation team" rather than an individual moderator\'s name.']},
                {'heading': '6. Who we share it with', 'body': [
                    'We do not sell your personal data. We use service providers who process data for us under their own terms and safeguards:',
                    '- hosting, database and file storage providers;',
                    '- Google Firebase Cloud Messaging, to deliver push notifications to your phone;',
                    '- map, place-name and routing services (for example OpenStreetMap-based services), which receive the coordinates needed to draw a map, name a place or plan a route;',
                    'We may also disclose information when the law requires it, to protect people\'s safety or our rights, or as part of a business transfer, with notice to you where appropriate.',
                    'Your data is stored on servers that may be outside Uganda. Where that happens we take steps to make sure it is protected to a comparable standard.']},
                {'heading': '7. How long we keep it', 'body': [
                    '- Your records stay while your account is open. You can delete individual records in the app.',
                    '- Short videos on road reports are deleted automatically after about 30 days.',
                    '- You can delete your account yourself from your Profile at any time. This permanently deletes your profile, vehicles, fuel, trips and share links, service records, trackers you registered, your places, road reports, reviews, votes, pictures and videos, payment screenshots, notifications and devices. It cannot be undone. Records of payments you made (amount, reference, status and dates) are kept for our accounting and legal duties, with no link to you.',
                    '- What remains: the moderation activity log (who did what, for safety and accountability), which is no longer linked to an account, and backups, which are overwritten within a short period.',
                    '- If you are the only owner of an organization that has other members, you must hand over ownership before you can delete your account.']},
                {'heading': '8. Security', 'body': [
                    'We protect data with encryption in transit, hashed passwords, role-based access, session controls and audit logs. No system is perfectly secure; please use a strong, unique password and tell us if you suspect a problem.']},
                {'heading': '9. Your rights', 'body': [
                    'You can ask us to: access the personal data we hold about you; correct it; delete it; restrict or object to some uses; or give you a copy. You can withdraw consent you have given (for example by turning off location in your device). You have the right to complain to the Personal Data Protection Office in Uganda. Email ' + c + ' and we will respond within a reasonable time. We may need to confirm who you are first.']},
                {'heading': '10. Children', 'body': [
                    'The Service is not for people under 18 and we do not knowingly collect their data. If you believe a child has an account, tell us and we will remove it.']},
                {'heading': '11. Changes', 'body': [
                    'We will update this policy when our practices change and tell you about material changes in the app or by email. The date at the top shows the latest version.']},
            ],
        },
        'community': {
            'title': 'Community Guidelines',
            'summary': 'How to contribute places, reviews, road reports, pictures and videos so the map stays useful and safe, and what happens when something goes wrong.',
            'sections': [
                {'heading': '1. The idea', 'body': [
                    'The community map is built by drivers for drivers. Contributions should be true, useful and respectful. By contributing you agree to these guidelines and to the Terms of Service.']},
                {'heading': '2. Places and reviews', 'body': [
                    '- Add real places that exist (fuel stations, garages, parking, car washes and so on) and describe them honestly.',
                    '- Write reviews from your own experience. Do not review your own business, ask friends to, or pay for reviews.',
                    '- Criticise the service, not the person. No insults, hate, threats or harassment.',
                    '- Do not post other people\'s private details. A business\'s public phone number, WhatsApp and email are fine.']},
                {'heading': '3. Road reports', 'body': [
                    '- Report only what you have seen, as it is now: accidents, roadblocks, floods, potholes, police checks and similar.',
                    '- Confirm or mark "cleared" honestly. Reports expire by themselves after a few hours.',
                    '- Never report while driving. Pull over first or ask a passenger.']},
                {'heading': '4. Pictures and videos', 'body': [
                    '- Show the place or the road, not people. Avoid faces and number plates.',
                    '- Only upload what you took yourself or have the right to share.',
                    '- No nudity, violence, graphic injuries or anything unlawful. Short videos are limited to 20 seconds.',
                    'New pictures and videos are checked by moderators before other people see them.']},
                {'heading': '5. Moderation', 'body': [
                    'Moderators review new contributions and reports from the community. They may approve, edit, hide or remove content. Anyone can flag content that breaks these guidelines. Reports are confidential: the person reported never learns who flagged them.',
                    'Decisions are made by the moderation team, not by an individual, and are recorded.']},
                {'heading': '6. If your content is hidden', 'body': [
                    'You will be told in the app and the reason. You can appeal once from the notification or from My contributions. A different moderator looks at it again and you will be told the outcome.']},
                {'heading': '7. Suspensions', 'body': [
                    'Serious or repeated breaches can lead to your account being suspended for a set period or until further notice, or closed. You will be told the reason and, for a timed suspension, when it ends. To dispute a suspension, contact ' + c + '.']},
                {'heading': '8. Questions', 'body': ['Email ' + c + '.']},
            ],
        },
    }


def index():
    docs = documents()
    return {'version': LEGAL_VERSION, 'updated': LEGAL_UPDATED,
            'documents': [{'slug': k, 'title': v['title'], 'summary': v['summary']} for k, v in docs.items()]}


def document(slug):
    doc = documents().get(slug)
    if doc is None:
        return None
    return {'slug': slug, 'version': LEGAL_VERSION, 'updated': LEGAL_UPDATED, **doc}
